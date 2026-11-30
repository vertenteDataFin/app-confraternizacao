import '../../core/utils/date_time_utils.dart';

class TimeClockRecord {
  final String empresaCode; // 1058 = Pedra, 1061 = Vertente
  final String unitName;
  final String registration;
  final String rubrica; // 0035, 0049, 0050, 0025
  final String rubricaLabel;
  final int minutes;
  final bool isOvertime;

  TimeClockRecord({
    required this.empresaCode,
    required this.unitName,
    required this.registration,
    required this.rubrica,
    required this.rubricaLabel,
    required this.minutes,
    required this.isOvertime,
  });

  String get formattedHours => DateTimeUtils.formatMinutes(minutes);
  String get formattedDecimal => DateTimeUtils.formatDecimalHours(minutes);
}

class TimeClockEmployeeSummary {
  final String registration;
  final String name;
  final String cargo;
  final String department;
  final String unit;
  final int he50Minutes;
  final int he100DiurnaMinutes;
  final int he100NoturnaMinutes;
  final int faltasMinutes;

  TimeClockEmployeeSummary({
    required this.registration,
    required this.name,
    required this.cargo,
    required this.department,
    required this.unit,
    this.he50Minutes = 0,
    this.he100DiurnaMinutes = 0,
    this.he100NoturnaMinutes = 0,
    this.faltasMinutes = 0,
  });

  int get totalOvertimeMinutes =>
      he50Minutes + he100DiurnaMinutes + he100NoturnaMinutes;

  String get formattedTotalOvertime =>
      DateTimeUtils.formatMinutes(totalOvertimeMinutes);

  String get formattedDecimalOvertime =>
      DateTimeUtils.formatDecimalHours(totalOvertimeMinutes);

  TimeClockEmployeeSummary copyWith({
    int? he50Minutes,
    int? he100DiurnaMinutes,
    int? he100NoturnaMinutes,
    int? faltasMinutes,
  }) {
    return TimeClockEmployeeSummary(
      registration: registration,
      name: name,
      cargo: cargo,
      department: department,
      unit: unit,
      he50Minutes: he50Minutes ?? this.he50Minutes,
      he100DiurnaMinutes: he100DiurnaMinutes ?? this.he100DiurnaMinutes,
      he100NoturnaMinutes: he100NoturnaMinutes ?? this.he100NoturnaMinutes,
      faltasMinutes: faltasMinutes ?? this.faltasMinutes,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'registration': registration,
      'name': name,
      'cargo': cargo,
      'department': department,
      'unit': unit,
      'he50Minutes': he50Minutes,
      'he100DiurnaMinutes': he100DiurnaMinutes,
      'he100NoturnaMinutes': he100NoturnaMinutes,
      'faltasMinutes': faltasMinutes,
    };
  }

  factory TimeClockEmployeeSummary.fromMap(Map<String, dynamic> map) {
    return TimeClockEmployeeSummary(
      registration: map['registration'] as String? ?? '',
      name: map['name'] as String? ?? '',
      cargo: map['cargo'] as String? ?? '',
      department: map['department'] as String? ?? '',
      unit: map['unit'] as String? ?? '',
      he50Minutes: (map['he50Minutes'] as num?)?.toInt() ?? 0,
      he100DiurnaMinutes: (map['he100DiurnaMinutes'] as num?)?.toInt() ?? 0,
      he100NoturnaMinutes: (map['he100NoturnaMinutes'] as num?)?.toInt() ?? 0,
      faltasMinutes: (map['faltasMinutes'] as num?)?.toInt() ?? 0,
    );
  }
}

class TimeClockBatchModel {
  final String id;
  final String period; // Ex: '08/2026'
  final String sourceName; // Ex: 'Consolidado Pedra & Vertente (08/2026)'
  final String uploadedBy;
  final String uploadedByEmail;
  final DateTime uploadedAt;
  final int totalEmployees;
  final List<TimeClockEmployeeSummary> summaries;

  TimeClockBatchModel({
    required this.id,
    required this.period,
    required this.sourceName,
    required this.uploadedBy,
    required this.uploadedByEmail,
    required this.uploadedAt,
    required this.totalEmployees,
    required this.summaries,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'period': period,
      'sourceName': sourceName,
      'uploadedBy': uploadedBy,
      'uploadedByEmail': uploadedByEmail,
      'uploadedAt': uploadedAt.toIso8601String(),
      'totalEmployees': totalEmployees,
      'summaries': summaries.map((s) => s.toMap()).toList(),
    };
  }

  factory TimeClockBatchModel.fromMap(Map<String, dynamic> map, {String? docId}) {
    final summariesRaw = map['summaries'] as List<dynamic>? ?? [];
    final summariesList = summariesRaw
        .whereType<Map<String, dynamic>>()
        .map((m) => TimeClockEmployeeSummary.fromMap(m))
        .toList();

    DateTime parsedDate;
    if (map['uploadedAt'] != null) {
      if (map['uploadedAt'] is String) {
        parsedDate = DateTime.tryParse(map['uploadedAt'] as String) ?? DateTime.now();
      } else {
        try {
          parsedDate = (map['uploadedAt'] as dynamic).toDate();
        } catch (_) {
          parsedDate = DateTime.now();
        }
      }
    } else {
      parsedDate = DateTime.now();
    }

    return TimeClockBatchModel(
      id: docId ?? map['id'] as String? ?? 'current_active',
      period: map['period'] as String? ?? '',
      sourceName: map['sourceName'] as String? ?? '',
      uploadedBy: map['uploadedBy'] as String? ?? 'Admin / RH',
      uploadedByEmail: map['uploadedByEmail'] as String? ?? '',
      uploadedAt: parsedDate,
      totalEmployees: (map['totalEmployees'] as num?)?.toInt() ?? summariesList.length,
      summaries: summariesList,
    );
  }
}

enum AuditStatus {
  compliant, // Horas no ponto <= Horas autorizadas no app
  unauthorizedExcess, // Horas no ponto > Horas autorizadas
  noAppRecord, // Tem horas no ponto mas nenhuma autorização no app
}

class DiscrepancyAuditItem {
  final TimeClockEmployeeSummary employee;
  final int appAuthorizedMinutes;
  final int timeClockOvertimeMinutes;
  final int appApprovedRequestsCount;

  DiscrepancyAuditItem({
    required this.employee,
    required this.appAuthorizedMinutes,
    required this.timeClockOvertimeMinutes,
    this.appApprovedRequestsCount = 0,
  });

  int get discrepancyMinutes =>
      timeClockOvertimeMinutes - appAuthorizedMinutes;

  bool get isExcess => discrepancyMinutes > 0;
  bool get isCompliant => discrepancyMinutes <= 0;

  AuditStatus get status {
    if (appAuthorizedMinutes == 0 && timeClockOvertimeMinutes > 0) {
      return AuditStatus.noAppRecord;
    }
    if (isExcess) {
      return AuditStatus.unauthorizedExcess;
    }
    return AuditStatus.compliant;
  }

  String get statusLabel {
    switch (status) {
      case AuditStatus.compliant:
        return 'Conforme';
      case AuditStatus.unauthorizedExcess:
        return 'Excesso Não Autorizado';
      case AuditStatus.noAppRecord:
        return 'Sem Autorização Prévia';
    }
  }

  String get formattedAuthorized =>
      DateTimeUtils.formatMinutes(appAuthorizedMinutes);

  String get formattedClock =>
      DateTimeUtils.formatMinutes(timeClockOvertimeMinutes);

  String get formattedDiscrepancy =>
      DateTimeUtils.formatMinutes(discrepancyMinutes.abs());

  /// Gera a minuta formal de Notificação de Advertência Disciplinar
  String generateDisciplinaryNotice({
    required String managerName,
    required String companyName,
    required String period,
  }) {
    final buffer = StringBuffer();
    buffer.writeln('======================================================================');
    buffer.writeln('             NOTIFICAÇÃO DE ADVERTÊNCIA DISCIPLINAR');
    buffer.writeln('======================================================================\n');
    buffer.writeln('EMPREGADOR: $companyName (${employee.unit})');
    buffer.writeln('EMPREGADO(A): ${employee.name}');
    buffer.writeln('MATRÍCULA: ${employee.registration}      CARGO: ${employee.cargo}');
    buffer.writeln('SETOR / DEPARTAMENTO: ${employee.department}');
    buffer.writeln('PERÍODO DE APURAÇÃO: $period\n');
    buffer.writeln('Prezado(a) Colaborador(a),\n');
    buffer.writeln('Vimos por meio deste instrumento adverti-lo(a) formalmente pelo descumprimento');
    buffer.writeln('das normas internas de controle de jornada e da Legislação Trabalhista (CLT),');
    buffer.writeln('tendo em vista a apuração das seguintes irregularidades no relógio de ponto:\n');
    buffer.writeln('• Horas Extras Registradas no Ponto Eletrônico: $formattedClock');
    buffer.writeln('• Horas Extras Previamente Autorizadas pelo Gestor: $formattedAuthorized');
    buffer.writeln('• EXCEDENTE NÃO AUTORIZADO: +$formattedDiscrepancy (${DateTimeUtils.formatDecimalHours(discrepancyMinutes)})\n');
    buffer.writeln('Ressaltamos que a realização de horas extras sem autorização prévia e expressa da');
    buffer.writeln('gestão do setor configura infração disciplinar passível de penalidades gradativas');
    buffer.writeln('(advertência verbal, advertência escrita, suspensão e rescisão por justa causa),');
    buffer.writeln('nos termos do Artigo 482 da Consolidação das Leis do Trabalho (CLT).\n');
    buffer.writeln('Solicitamos a imediata regularização da sua conduta para que fatos semelhantes');
    buffer.writeln('não voltem a ocorrer.\n\n');
    buffer.writeln('Local e Data: ________________________, _____/_____/2026\n\n\n');
    buffer.writeln('________________________________________      ________________________________________');
    buffer.writeln('        Assinatura do Empregador                         Assinatura do Empregado');
    buffer.writeln('     ($managerName - Gestão de Setor)                (${employee.name})');
    return buffer.toString();
  }
}
