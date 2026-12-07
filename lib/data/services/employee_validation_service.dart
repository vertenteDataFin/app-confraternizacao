import 'dart:async';
import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/services.dart';

class EmployeeValidationService {
  static final EmployeeValidationService _instance = EmployeeValidationService._internal();
  factory EmployeeValidationService() => _instance;
  EmployeeValidationService._internal();

  Map<String, Map<String, dynamic>>? _cachedEmployees;
  List<Map<String, dynamic>>? _uniqueList;

  String _normalize(String text) {
    var str = text.toLowerCase().trim();
    const withDia = 'ÀÁÂÃÄÅàáâãäåÒÓÔÕÕÖØòóôõöøÈÉÊËèéêëðÇçÐÌÍÎÏìíîïÙÚÛÜùúûüÑñŠšŸÿýŽž';
    const withoutDia = 'AAAAAAaaaaaaOOOOOOOooooooEEEEeeeeoCcDIIIIiiiiUUUUuuuuNnSsYyyZz';
    for (int i = 0; i < withDia.length; i++) {
      str = str.replaceAll(withDia[i], withoutDia[i]);
    }
    return str;
  }

  /// Colaboradores incluídos manualmente pelo RH (fora da folha embarcada no app)
  static const String _extraCollection = 'event_extra_employees';
  static const Duration _extraTtl = Duration(seconds: 30);

  Map<String, dynamic>? _baseRaw;
  Map<String, Map<String, dynamic>> _extras = {};
  DateTime? _extrasLoadedAt;

  /// Colaboradores da folha que o RH excluiu da lista (matrícula -> nome)
  static const String _hiddenCollection = 'event_hidden_employees';
  Map<String, String> _hidden = {};

  CollectionReference<Map<String, dynamic>> get _hiddenRef =>
      FirebaseFirestore.instance.collection(_hiddenCollection);

  CollectionReference<Map<String, dynamic>> get _extraRef =>
      FirebaseFirestore.instance.collection(_extraCollection);

  /// Lê do Firestore os colaboradores adicionados pelo RH. Em caso de falha
  /// (sem internet, por exemplo) mantém o que já estava em memória.
  Future<void> _refreshExtras({bool force = false}) async {
    final loadedAt = _extrasLoadedAt;
    if (!force && loadedAt != null && DateTime.now().difference(loadedAt) < _extraTtl) return;

    try {
      final snapshot = await _extraRef.get().timeout(const Duration(seconds: 8));
      final Map<String, Map<String, dynamic>> loaded = {};
      for (final doc in snapshot.docs) {
        final data = Map<String, dynamic>.from(doc.data());
        data['registration'] = doc.id;
        data['manual'] = true;
        loaded[doc.id] = data;
      }
      final hiddenSnapshot = await _hiddenRef.get().timeout(const Duration(seconds: 8));
      _extras = loaded;
      _hidden = {
        for (final doc in hiddenSnapshot.docs) doc.id: (doc.data()['name'] as String?) ?? doc.id,
      };
      _cachedEmployees = null; // força a remontagem da lista unificada
    } catch (_) {
      // Mantém a lista anterior; tenta de novo depois do intervalo.
    }
    _extrasLoadedAt = DateTime.now();
  }

  /// Carrega a base oficial de colaboradores ativos da folha de pagamento,
  /// somada aos colaboradores adicionados manualmente pelo RH.
  Future<Map<String, Map<String, dynamic>>> _loadEmployees() async {
    await _refreshExtras();
    if (_cachedEmployees != null) return _cachedEmployees!;

    try {
      _baseRaw ??= json.decode(await rootBundle.loadString('assets/data/active_employees.json'))
          as Map<String, dynamic>;

      final Map<String, Map<String, dynamic>> parsed = {};
      final List<Map<String, dynamic>> unique = [];

      void add(String key, Map<String, dynamic> value) {
        if (parsed.containsKey(key)) return; // a folha tem prioridade sobre o cadastro manual
        parsed[key] = value;
        unique.add(value);
        // Normaliza com e sem zeros à esquerda para busca flexível
        final intVal = int.tryParse(key);
        if (intVal != null) {
          parsed[intVal.toString()] = value;
        }
      }

      _baseRaw!.forEach((key, value) {
        if (value is Map<String, dynamic> && !_hidden.containsKey(key)) add(key, value);
      });
      _extras.forEach(add);

      // Ordena a lista única alfabeticamente por nome
      unique.sort((a, b) => (a['name'] as String? ?? '').compareTo(b['name'] as String? ?? ''));

      _cachedEmployees = parsed;
      _uniqueList = unique;
      return _cachedEmployees!;
    } catch (e) {
      return {};
    }
  }

  /// Inclui um colaborador que não está na folha embarcada no app.
  /// Sem matrícula informada, gera um identificador próprio ("RH" + número).
  /// Lança [StateError] com mensagem pronta para exibir quando já existir
  /// alguém com a mesma matrícula ou o mesmo nome.
  Future<Map<String, dynamic>> addExtraEmployee({
    required String name,
    required String unitGroup, // 'Pedra' ou 'Vertente'
    String registration = '',
    String cargo = '',
    bool selfRegistered = false, // a própria pessoa se incluiu na tela de confirmação
  }) async {
    final cleanName = name.trim().replaceAll(RegExp(r'\s+'), ' ');
    var reg = registration.trim().toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]'), '');
    final intReg = int.tryParse(reg);
    if (intReg != null) reg = intReg.toString();

    await _refreshExtras(force: true);
    final employees = await _loadEmployees();

    if (reg.isNotEmpty && employees.containsKey(reg)) {
      throw StateError('Já existe um colaborador com a matrícula $reg: ${employees[reg]!['name']}.');
    }
    final normName = _normalize(cleanName);
    for (final emp in _uniqueList ?? const <Map<String, dynamic>>[]) {
      if (_normalize(emp['name'] as String? ?? '') == normName) {
        throw StateError('$cleanName já está na lista.');
      }
    }

    if (reg.isEmpty) {
      reg = '${selfRegistered ? 'SC' : 'RH'}${DateTime.now().millisecondsSinceEpoch ~/ 1000}';
    }

    final data = <String, dynamic>{
      'registration': reg,
      'name': cleanName,
      'cargo': cargo.trim(),
      'sector': '',
      'unit': 'Fazenda $unitGroup',
      'regional': 'Regional $unitGroup',
      'manual': true,
      'selfRegistered': selfRegistered,
      'createdAt': FieldValue.serverTimestamp(),
    };

    await _extraRef.doc(reg).set(data).timeout(const Duration(seconds: 20));
    await _refreshExtras(force: true);
    return data;
  }

  /// Atualiza um colaborador incluído manualmente (pelo RH ou pela própria pessoa).
  Future<void> updateExtraEmployee(
    String registration, {
    required String name,
    required String unitGroup,
    required bool selfRegistered,
  }) async {
    await _extraRef.doc(registration.trim()).update({
      'name': name.trim().replaceAll(RegExp(r'\s+'), ' '),
      'unit': 'Fazenda $unitGroup',
      'regional': 'Regional $unitGroup',
      'selfRegistered': selfRegistered,
    }).timeout(const Duration(seconds: 20));
    await _refreshExtras(force: true);
  }

  /// Exclui da lista um colaborador da folha (deixa de aparecer na busca e no painel).
  Future<void> hideEmployee(String registration, String name) async {
    await _hiddenRef.doc(registration.trim()).set({
      'name': name,
      'hiddenAt': FieldValue.serverTimestamp(),
    }).timeout(const Duration(seconds: 20));
    await _refreshExtras(force: true);
  }

  /// Devolve à lista um colaborador da folha excluído pelo RH.
  Future<void> unhideEmployee(String registration) async {
    await _hiddenRef.doc(registration.trim()).delete().timeout(const Duration(seconds: 20));
    await _refreshExtras(force: true);
  }

  /// Colaboradores da folha excluídos pelo RH (matrícula -> nome).
  Future<Map<String, String>> getHiddenEmployees() async {
    await _refreshExtras();
    return Map.of(_hidden);
  }

  /// Remove um colaborador adicionado manualmente pelo RH.
  Future<void> removeExtraEmployee(String registration) async {
    await _extraRef.doc(registration.trim()).delete().timeout(const Duration(seconds: 20));
    await _refreshExtras(force: true);
  }

  /// Retorna a lista de todos os colaboradores ativos
  Future<List<Map<String, dynamic>>> getAllActiveEmployees() async {
    await _loadEmployees();
    return _uniqueList ?? [];
  }

  /// Busca colaborador ativo pelo número da matrícula
  Future<Map<String, dynamic>?> findByRegistration(String registration) async {
    final employees = await _loadEmployees();
    final cleanReg = registration.trim();
    if (cleanReg.isEmpty) return null;

    if (employees.containsKey(cleanReg)) {
      return employees[cleanReg];
    }

    final intVal = int.tryParse(cleanReg);
    if (intVal != null && employees.containsKey(intVal.toString())) {
      return employees[intVal.toString()];
    }

    return null;
  }

  /// Busca colaborador ativo por correspondência de nome
  Future<Map<String, dynamic>?> findByName(String name) async {
    final list = await getAllActiveEmployees();
    final normQuery = _normalize(name);
    if (normQuery.length < 3) return null;

    // 1. Correspondência exata
    for (final emp in list) {
      final empName = _normalize(emp['name'] as String? ?? '');
      if (empName == normQuery) return emp;
    }

    // 2. Correspondência se o nome começar exatamente com a query ou for único
    final matches = list.where((emp) {
      final empName = _normalize(emp['name'] as String? ?? '');
      return empName.contains(normQuery);
    }).toList();

    if (matches.length == 1) {
      return matches.first;
    }

    return null;
  }

  /// Pesquisa sugestões de colaboradores por nome, matrícula ou setor
  Future<List<Map<String, dynamic>>> search(String query) async {
    final list = await getAllActiveEmployees();
    final q = _normalize(query);
    if (q.isEmpty) return list;

    return list.where((emp) {
      final name = _normalize(emp['name'] as String? ?? '');
      final reg = (emp['registration'] as String? ?? '').toLowerCase();
      final cargo = _normalize(emp['cargo'] as String? ?? '');
      final sector = _normalize(emp['sector'] as String? ?? '');
      final unit = _normalize(emp['unit'] as String? ?? '');
      return name.contains(q) || reg.contains(q) || cargo.contains(q) || sector.contains(q) || unit.contains(q);
    }).toList();
  }

  /// Pesquisa rápida focada no nome para autocomplete
  Future<List<Map<String, dynamic>>> searchByNameSuggestions(String query) async {
    final list = await getAllActiveEmployees();
    final q = _normalize(query);
    if (q.length < 2) return [];

    return list.where((emp) {
      final name = _normalize(emp['name'] as String? ?? '');
      final words = q.split(' ').where((w) => w.isNotEmpty).toList();
      return words.every((w) => name.contains(w));
    }).take(8).toList();
  }

  /// Verifica se a matrícula é de um funcionário ativo na folha
  Future<bool> isActive(String registration) async {
    final emp = await findByRegistration(registration);
    return emp != null;
  }

  /// Retorna o total de colaboradores ativos cadastrados
  Future<int> getActiveCount() async {
    final list = await getAllActiveEmployees();
    return list.length;
  }
}
