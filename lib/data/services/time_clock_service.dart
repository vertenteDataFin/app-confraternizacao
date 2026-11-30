import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import '../models/overtime_request_model.dart';
import '../models/time_clock_record_model.dart';
import 'employee_validation_service.dart';

class TimeClockService {
  static final TimeClockService _instance = TimeClockService._internal();
  factory TimeClockService() => _instance;
  TimeClockService._internal();

  final EmployeeValidationService _employeeService = EmployeeValidationService();
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  static const String _batchesCollection = 'time_clock_batches';
  static const String _activeBatchDoc = 'current_active';

  // Cache em memória compartilhado em toda a aplicação
  List<TimeClockEmployeeSummary> _cachedSummaries = [];
  String _cachedSourceName = '';
  TimeClockBatchModel? _cachedBatch;

  List<TimeClockEmployeeSummary> get cachedSummaries => List.unmodifiable(_cachedSummaries);
  String get cachedSourceName => _cachedSourceName;
  TimeClockBatchModel? get cachedBatch => _cachedBatch;
  bool get hasCachedData => _cachedSummaries.isNotEmpty;

  final ValueNotifier<List<TimeClockEmployeeSummary>> summariesNotifier = ValueNotifier([]);
  final ValueNotifier<String> sourceNameNotifier = ValueNotifier('');
  final ValueNotifier<TimeClockBatchModel?> batchNotifier = ValueNotifier(null);

  void setCachedSummaries(List<TimeClockEmployeeSummary> summaries, String sourceName) {
    _cachedSummaries = summaries;
    _cachedSourceName = sourceName;
    summariesNotifier.value = summaries;
    sourceNameNotifier.value = sourceName;
  }

  void clearCache() {
    _cachedSummaries = [];
    _cachedSourceName = '';
    _cachedBatch = null;
    summariesNotifier.value = [];
    sourceNameNotifier.value = '';
    batchNotifier.value = null;
  }

  /// Salva e publica a apuração oficial no Cloud Firestore para toda a empresa
  Future<void> publishBatchToFirestore(TimeClockBatchModel batch) async {
    final batchData = batch.toMap();
    // 1. Atualiza documento ativo oficial
    await _firestore.collection(_batchesCollection).doc(_activeBatchDoc).set(batchData);
    // 2. Registra histórico arquivado
    final archiveId = batch.id.isNotEmpty && batch.id != _activeBatchDoc
        ? batch.id
        : DateTime.now().millisecondsSinceEpoch.toString();
    await _firestore.collection(_batchesCollection).doc(archiveId).set(batchData);

    _cachedBatch = batch;
    batchNotifier.value = batch;
    setCachedSummaries(batch.summaries, batch.sourceName);
  }

  /// Busca a apuração mais recente publicada pelo RH no Firestore
  Future<TimeClockBatchModel?> getLatestBatchFromFirestore() async {
    try {
      final doc = await _firestore.collection(_batchesCollection).doc(_activeBatchDoc).get();
      if (!doc.exists || doc.data() == null) {
        return null;
      }
      final batch = TimeClockBatchModel.fromMap(doc.data()!, docId: doc.id);
      _cachedBatch = batch;
      batchNotifier.value = batch;
      setCachedSummaries(batch.summaries, batch.sourceName);
      return batch;
    } catch (_) {
      return null;
    }
  }

  /// Stream em tempo real da apuração oficial publicada pelo RH
  Stream<TimeClockBatchModel?> streamLatestBatch() {
    return _firestore.collection(_batchesCollection).doc(_activeBatchDoc).snapshots().map((doc) {
      if (!doc.exists || doc.data() == null) {
        return null;
      }
      final batch = TimeClockBatchModel.fromMap(doc.data()!, docId: doc.id);
      _cachedBatch = batch;
      batchNotifier.value = batch;
      setCachedSummaries(batch.summaries, batch.sourceName);
      return batch;
    });
  }

  static const Map<String, String> rubricasNames = {
    '0035': 'Horas Extras 50% Diurnas',
    '0049': 'Horas Extras 100% Diurnas',
    '0050': 'Horas Extras 100% Noturnas',
    '0025': 'Faltas / Ausências',
  };

  static const Map<String, String> empresaNames = {
    '1058': 'Fazenda Pedra',
    '1061': 'Fazenda Vertente',
  };

  /// Remove acentos e normaliza para comparações seguras e sem sensibilidade a caixa/espaços
  static String normalizeString(String text) {
    var str = text.toLowerCase().trim();
    const withDia = 'ÀÁÂÃÄÅàáâãäåÒÓÔÕÕÖØòóôõöøÈÉÊËèéêëðÇçÐÌÍÎÏìíîïÙÚÛÜùúûüÑñŠšŸÿýŽž';
    const withoutDia = 'AAAAAAaaaaaaOOOOOOOooooooEEEEeeeeoCcDIIIIiiiiUUUUuuuuNnSsYyyZz';
    for (int i = 0; i < withDia.length; i++) {
      str = str.replaceAll(withDia[i], withoutDia[i]);
    }
    return str;
  }

  /// Converte string de horas do arquivo (ex: 00000001549 -> 15h 49m = 949 minutos)
  int parseTimeToMinutes(String raw) {
    final s = raw.trim().replaceFirst(RegExp(r'^0+'), '');
    if (s.isEmpty) return 0;

    int hours = 0;
    int minutes = 0;

    if (s.length <= 2) {
      minutes = int.tryParse(s) ?? 0;
    } else {
      minutes = int.tryParse(s.substring(s.length - 2)) ?? 0;
      hours = int.tryParse(s.substring(0, s.length - 2)) ?? 0;
    }

    return (hours * 60) + minutes;
  }

  /// Faz o parse de texto bruto de um arquivo .TXT do ponto
  Future<List<TimeClockEmployeeSummary>> parseTimeClockTxt(
    String content, {
    String? sourceName,
  }) async {
    final lines = const LineSplitter().convert(content);
    final Map<String, Map<String, dynamic>> employeeAggregator = {};

    for (final line in lines) {
      final trimmed = line.trim();
      if (trimmed.isEmpty) continue;

      final parts = trimmed.split(';');
      if (parts.length < 7) continue;

      final empresa = parts[1].trim();
      final registration = (int.tryParse(parts[3].trim()) ?? 0).toString();
      final rubrica = parts[4].trim();
      final minutes = parseTimeToMinutes(parts[6].trim());

      if (registration == '0') continue;

      if (!employeeAggregator.containsKey(registration)) {
        // Busca cadastro enriquecido oficial
        final emp = await _employeeService.findByRegistration(registration);
        final defaultUnit = empresaNames[empresa] ?? 'Fazenda $empresa';

        employeeAggregator[registration] = {
          'registration': registration,
          'name': emp?['name'] ?? 'Colaborador Matrícula $registration',
          'cargo': emp?['cargo'] ?? 'Operacional',
          // O cadastro oficial active_employees.json armazena o departamento no campo 'sector'
          'department': emp?['sector'] ?? emp?['department'] ?? 'Geral',
          'unit': emp?['unit'] ?? defaultUnit,
          'he50Minutes': 0,
          'he100DiurnaMinutes': 0,
          'he100NoturnaMinutes': 0,
          'faltasMinutes': 0,
        };
      }

      final item = employeeAggregator[registration]!;
      switch (rubrica) {
        case '0035':
          item['he50Minutes'] = (item['he50Minutes'] as int) + minutes;
          break;
        case '0049':
          item['he100DiurnaMinutes'] = (item['he100DiurnaMinutes'] as int) + minutes;
          break;
        case '0050':
          item['he100NoturnaMinutes'] = (item['he100NoturnaMinutes'] as int) + minutes;
          break;
        case '0025':
          item['faltasMinutes'] = (item['faltasMinutes'] as int) + minutes;
          break;
      }
    }

    final result = employeeAggregator.values.map((map) {
      return TimeClockEmployeeSummary(
        registration: map['registration'] as String,
        name: map['name'] as String,
        cargo: map['cargo'] as String,
        department: map['department'] as String,
        unit: map['unit'] as String,
        he50Minutes: map['he50Minutes'] as int,
        he100DiurnaMinutes: map['he100DiurnaMinutes'] as int,
        he100NoturnaMinutes: map['he100NoturnaMinutes'] as int,
        faltasMinutes: map['faltasMinutes'] as int,
      );
    }).toList()
      ..sort((a, b) => b.totalOvertimeMinutes.compareTo(a.totalOvertimeMinutes));

    if (sourceName != null && sourceName.isNotEmpty) {
      setCachedSummaries(result, sourceName);
    }

    return result;
  }

  /// Realiza o cruzamento auditado entre o Relógio de Ponto e as Horas Autorizadas no App
  List<DiscrepancyAuditItem> crossReferenceAudit({
    required List<TimeClockEmployeeSummary> clockSummaries,
    required List<OvertimeRequestModel> appApprovedRequests,
    String? departmentFilter,
    String? unitFilter,
  }) {
    // 1. Agrupa minutos aprovados no app por matrícula do colaborador
    final Map<String, int> appMinutesByReg = {};
    final Map<String, int> appCountByReg = {};

    for (final req in appApprovedRequests) {
      if (!req.isApproved) continue;
      final reg = req.employeeRegistration.trim();
      appMinutesByReg[reg] = (appMinutesByReg[reg] ?? 0) + req.totalMinutes;
      appCountByReg[reg] = (appCountByReg[reg] ?? 0) + 1;
    }

    // 2. Filtra resumos do relógio de ponto
    var list = clockSummaries;
    if (departmentFilter != null &&
        departmentFilter.isNotEmpty &&
        departmentFilter != 'Todos' &&
        departmentFilter != 'Todas') {
      final normFilter = normalizeString(departmentFilter);
      list = list.where((e) => normalizeString(e.department) == normFilter).toList();
    }
    if (unitFilter != null &&
        unitFilter.isNotEmpty &&
        unitFilter != 'Todas' &&
        unitFilter != 'Todos') {
      final normUnit = normalizeString(unitFilter);
      list = list.where((e) => normalizeString(e.unit) == normUnit).toList();
    }

    // 3. Monta itens de auditoria
    final List<DiscrepancyAuditItem> auditItems = [];

    for (final emp in list) {
      final authMins = appMinutesByReg[emp.registration] ?? 0;
      final count = appCountByReg[emp.registration] ?? 0;

      auditItems.add(
        DiscrepancyAuditItem(
          employee: emp,
          appAuthorizedMinutes: authMins,
          timeClockOvertimeMinutes: emp.totalOvertimeMinutes,
          appApprovedRequestsCount: count,
        ),
      );
    }

    // Ordena: primeiro os maiores excessos não autorizados
    auditItems.sort((a, b) {
      if (a.isExcess && !b.isExcess) return -1;
      if (!a.isExcess && b.isExcess) return 1;
      return b.discrepancyMinutes.compareTo(a.discrepancyMinutes);
    });

    return auditItems;
  }

  /// Carrega o arquivo padrão de exemplo de Agosto/2026 para demonstração imediata
  Future<String> loadSampleAugustTxt({required bool isPedra}) async {
    if (isPedra) {
      return '''0;1058;000;000000588;0049;0000;00000000411;00000000000;
0;1058;000;000001183;0025;0000;00000002920;00000000000;
0;1058;000;000000676;0049;0000;00000001328;00000000000;
0;1058;000;000000540;0049;0000;00000003510;00000000000;
0;1058;000;000001269;0049;0000;00000003727;00000000000;
0;1058;000;000001052;0049;0000;00000001047;00000000000;
0;1058;000;000001152;0049;0000;00000002814;00000000000;
0;1058;000;000001237;0049;0000;00000002314;00000000000;
0;1058;000;000000957;0049;0000;00000000110;00000000000;
0;1058;000;000001156;0049;0000;00000001939;00000000000;
0;1058;000;000000879;0049;0000;00000000545;00000000000;
0;1058;000;000000879;0025;0000;00000000720;00000000000;
0;1058;000;000001217;0049;0000;00000000655;00000000000;
0;1058;000;000000421;0049;0000;00000001430;00000000000;
0;1058;000;000001270;0035;0000;00000001021;00000000000;
0;1058;000;000001270;0049;0000;00000001239;00000000000;
0;1058;000;000000551;0049;0000;00000000021;00000000000;
0;1058;000;000000551;0025;0000;00000001440;00000000000;
0;1058;000;000001264;0049;0000;00000002908;00000000000;
0;1058;000;000001081;0025;0000;00000001620;00000000000;
0;1058;000;000001161;0049;0000;00000001012;00000000000;
0;1058;000;000001062;0049;0000;00000003312;00000000000;
0;1058;000;000001137;0049;0000;00000000058;00000000000;
0;1058;000;000000583;0049;0000;00000000340;00000000000;
0;1058;000;000001188;0049;0000;00000003018;00000000000;
0;1058;000;000001230;0049;0000;00000000655;00000000000;
0;1058;000;000000871;0025;0000;00000002920;00000000000;
0;1058;000;000000136;0049;0000;00000000330;00000000000;
0;1058;000;000001186;0049;0000;00000001448;00000000000;
0;1058;000;000001018;0049;0000;00000000929;00000000000;
0;1058;000;000001215;0049;0000;00000001120;00000000000;
0;1058;000;000001220;0049;0000;00000002249;00000000000;
0;1058;000;000000398;0025;0000;00000002920;00000000000;
0;1058;000;000001243;0049;0000;00000000521;00000000000;
0;1058;000;000001272;0035;0000;00000000717;00000000000;
0;1058;000;000001272;0049;0000;00000001056;00000000000;
0;1058;000;000001228;0049;0000;00000001455;00000000000;
0;1058;000;000000932;0049;0000;00000000813;00000000000;
0;1058;000;000001058;0049;0000;00000000357;00000000000;
0;1058;000;000000668;0025;0000;00000002920;00000000000;
0;1058;000;000001265;0049;0000;00000000926;00000000000;
0;1058;000;000001265;0050;0000;00000003054;00000000000;
0;1058;000;000001239;0049;0000;00000000305;00000000000;
0;1058;000;000001210;0049;0000;00000002446;00000000000;
0;1058;000;000001252;0049;0000;00000001258;00000000000;
0;1058;000;000001070;0049;0000;00000002719;00000000000;
0;1058;000;000001146;0049;0000;00000000655;00000000000;
0;1058;000;000000820;0049;0000;00000000301;00000000000;
0;1058;000;000001227;0049;0000;00000002513;00000000000;
0;1058;000;000001203;0049;0000;00000000413;00000000000;
0;1058;000;000001203;0050;0000;00000001426;00000000000;
0;1058;000;000000644;0049;0000;00000000926;00000000000;
0;1058;000;000001119;0049;0000;00000000305;00000000000;
0;1058;000;000001119;0025;0000;00000002200;00000000000;
0;1058;000;000000770;0049;0000;00000001519;00000000000;
0;1058;000;000001248;0049;0000;00000000735;00000000000;
0;1058;000;000001248;0050;0000;00000002657;00000000000;
0;1058;000;000001142;0049;0000;00000002955;00000000000;
0;1058;000;000001271;0049;0000;00000001316;00000000000;
0;1058;000;000001267;0049;0000;00000000549;00000000000;
0;1058;000;000000900;0049;0000;00000001036;00000000000;
0;1058;000;000000900;0050;0000;00000002521;00000000000;
0;1058;000;000001056;0049;0000;00000002422;00000000000;''';
    } else {
      return '''0;1061;000;000001233;0049;0000;00000001549;00000000000;
0;1061;000;000001095;0049;0000;00000000027;00000000000;
0;1061;000;000001053;0025;0000;00000002920;00000000000;
0;1061;000;000001218;0049;0000;00000000310;00000000000;
0;1061;000;000001235;0049;0000;00000001147;00000000000;
0;1061;000;000001242;0049;0000;00000002124;00000000000;
0;1061;000;000000805;0049;0000;00000001924;00000000000;
0;1061;000;000000408;0049;0000;00000001145;00000000000;
0;1061;000;000000980;0049;0000;00000001252;00000000000;
0;1061;000;000000980;0025;0000;00000001440;00000000000;
0;1061;000;000001246;0049;0000;00000001919;00000000000;
0;1061;000;000001240;0049;0000;00000001324;00000000000;
0;1061;000;000001240;0050;0000;00000000600;00000000000;
0;1061;000;000001234;0049;0000;00000000226;00000000000;
0;1061;000;000001219;0049;0000;00000000226;00000000000;
0;1061;000;000001254;0049;0000;00000000635;00000000000;
0;1061;000;000001057;0049;0000;00000004122;00000000000;
0;1061;000;000001244;0049;0000;00000006129;00000000000;
0;1061;000;000001170;0049;0000;00000000457;00000000000;
0;1061;000;000000661;0049;0000;00000000256;00000000000;
0;1061;000;000000378;0049;0000;00000002758;00000000000;
0;1061;000;000000378;0050;0000;00000000025;00000000000;
0;1061;000;000001268;0049;0000;00000001037;00000000000;
0;1061;000;000001225;0049;0000;00000000903;00000000000;
0;1061;000;000001260;0049;0000;00000000849;00000000000;
0;1061;000;000001241;0049;0000;00000002026;00000000000;
0;1061;000;000001206;0049;0000;00000000122;00000000000;
0;1061;000;000001135;0049;0000;00000000938;00000000000;
0;1061;000;000000835;0049;0000;00000004141;00000000000;
0;1061;000;000001193;0049;0000;00000001541;00000000000;
0;1061;000;000000548;0049;0000;00000000754;00000000000;
0;1061;000;000000128;0049;0000;00000003150;00000000000;
0;1061;000;000001199;0049;0000;00000000539;00000000000;
0;1061;000;000001169;0049;0000;00000000212;00000000000;
0;1061;000;000001259;0035;0000;00000003252;00000000000;
0;1061;000;000001259;0049;0000;00000001605;00000000000;''';
    }
  }
}
