import 'dart:convert';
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

  /// Carrega a base oficial de colaboradores ativos da folha de pagamento
  Future<Map<String, Map<String, dynamic>>> _loadEmployees() async {
    if (_cachedEmployees != null) return _cachedEmployees!;

    try {
      final jsonString = await rootBundle.loadString('assets/data/active_employees.json');
      final Map<String, dynamic> rawMap = json.decode(jsonString);

      final Map<String, Map<String, dynamic>> parsed = {};
      final List<Map<String, dynamic>> unique = [];

      rawMap.forEach((key, value) {
        if (value is Map<String, dynamic>) {
          parsed[key] = value;
          unique.add(value);
          // Normaliza com e sem zeros à esquerda para busca flexível
          final intVal = int.tryParse(key);
          if (intVal != null) {
            parsed[intVal.toString()] = value;
          }
        }
      });

      // Ordena a lista única alfabeticamente por nome
      unique.sort((a, b) => (a['name'] as String? ?? '').compareTo(b['name'] as String? ?? ''));

      _cachedEmployees = parsed;
      _uniqueList = unique;
      return _cachedEmployees!;
    } catch (e) {
      return {};
    }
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
