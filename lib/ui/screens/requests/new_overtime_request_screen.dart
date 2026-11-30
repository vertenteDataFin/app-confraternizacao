import 'package:flutter/material.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/utils/date_time_utils.dart';
import '../../../data/models/overtime_request_model.dart';
import '../../../data/models/user_profile_model.dart';
import '../../../data/services/auth_service.dart';
import '../../../data/services/employee_validation_service.dart';
import '../../../data/services/overtime_service.dart';
import '../../widgets/custom_text_field.dart';

class NewOvertimeRequestScreen extends StatefulWidget {
  final UserProfileModel? currentUserProfile;

  const NewOvertimeRequestScreen({
    super.key,
    this.currentUserProfile,
  });

  @override
  State<NewOvertimeRequestScreen> createState() => _NewOvertimeRequestScreenState();
}

class _NewOvertimeRequestScreenState extends State<NewOvertimeRequestScreen> {
  final _formKey = GlobalKey<FormState>();
  final _overtimeService = OvertimeService();
  final _authService = AuthService();
  final _employeeService = EmployeeValidationService();

  bool _isLoading = false;
  bool _isForSelf = true;
  Map<String, dynamic>? _validatedEmployee;
  List<Map<String, dynamic>> _colleagueNameSuggestions = [];
  bool _showColleagueSuggestions = false;

  // Form Fields
  final _employeeNameController = TextEditingController();
  final _registrationController = TextEditingController();
  final _customReasonController = TextEditingController();
  final _notesController = TextEditingController();

  late String _selectedDepartment;
  late DateTime _selectedDate;
  TimeOfDay _startTime = const TimeOfDay(hour: 18, minute: 0);
  TimeOfDay _endTime = const TimeOfDay(hour: 22, minute: 0);
  String _selectedReason = AppConstants.defaultReasons.first;

  OvertimeRateCalculation get _calculatedRate => DateTimeUtils.calculateOvertimeRate(
        date: _selectedDate,
        startTime: _startTime,
        endTime: _endTime,
        department: _selectedDepartment,
      );

  List<UserProfileModel> _managersList = [];
  UserProfileModel? _selectedManager;

  @override
  void initState() {
    super.initState();
    _selectedDate = DateTime.now();
    _selectedDepartment = widget.currentUserProfile?.department.isNotEmpty == true && AppConstants.departments.contains(widget.currentUserProfile!.department)
        ? widget.currentUserProfile!.department
        : AppConstants.departments.first;

    _populateUserData();
    _loadManagers();
  }

  void _selectColleague(Map<String, dynamic> emp) {
    setState(() {
      _validatedEmployee = emp;
      _employeeNameController.text = emp['name'] as String? ?? '';
      _registrationController.text = emp['registration'] as String? ?? '';
      final sector = emp['sector'] as String? ?? '';
      if (AppConstants.departments.contains(sector)) {
        _selectedDepartment = sector;
      }
      _colleagueNameSuggestions = [];
      _showColleagueSuggestions = false;
    });
  }

  Future<void> _checkColleagueRegistration(String val) async {
    if (_isForSelf) return;
    final clean = val.trim();
    if (clean.isEmpty) {
      setState(() {
        _validatedEmployee = null;
        _colleagueNameSuggestions = [];
        _showColleagueSuggestions = false;
      });
      return;
    }

    final emp = await _employeeService.findByRegistration(clean);
    if (mounted) {
      if (emp != null) {
        _selectColleague(emp);
      } else {
        setState(() => _validatedEmployee = null);
      }
    }
  }

  Future<void> _onColleagueNameChanged(String val) async {
    if (_isForSelf) return;
    final clean = val.trim();
    if (clean.length < 2) {
      setState(() {
        _colleagueNameSuggestions = [];
        _showColleagueSuggestions = false;
      });
      return;
    }

    final suggestions = await _employeeService.searchByNameSuggestions(clean);
    if (mounted) {
      setState(() {
        _colleagueNameSuggestions = suggestions;
        _showColleagueSuggestions = suggestions.isNotEmpty;
      });
    }

    final exact = await _employeeService.findByName(clean);
    if (exact != null && mounted) {
      _selectColleague(exact);
    }
  }

  void _populateUserData() {
    if (_isForSelf && widget.currentUserProfile != null) {
      _employeeNameController.text = widget.currentUserProfile!.name;
      _registrationController.text = widget.currentUserProfile!.registration;
      if (AppConstants.departments.contains(widget.currentUserProfile!.department)) {
        _selectedDepartment = widget.currentUserProfile!.department;
      }
    }
  }

  Future<void> _loadManagers() async {
    final list = await _authService.getManagersList();
    if (mounted) {
      setState(() {
        _managersList = list;
        _autoSelectSectorManager();
      });
    }
  }

  void _autoSelectSectorManager() {
    if (_managersList.isEmpty) {
      _selectedManager = null;
      return;
    }

    // Procura primeiro um gestor específico do setor selecionado
    final sectorManager = _managersList.firstWhere(
      (m) => m.department == _selectedDepartment && m.role == AppConstants.roleManager,
      orElse: () => _managersList.firstWhere(
        (m) => m.department == _selectedDepartment,
        orElse: () => _managersList.first,
      ),
    );

    _selectedManager = sectorManager;
  }

  @override
  void dispose() {
    _employeeNameController.dispose();
    _registrationController.dispose();
    _customReasonController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  int get _calculatedMinutes {
    final startStr = DateTimeUtils.formatTimeOfDay(_startTime);
    final endStr = DateTimeUtils.formatTimeOfDay(_endTime);
    return DateTimeUtils.calculateMinutes(startStr, endStr);
  }

  Future<void> _pickDate() async {
    try {
      final now = DateTime.now();
      final normalizedSelected = DateTime(_selectedDate.year, _selectedDate.month, _selectedDate.day);
      final firstDate = DateTime(now.year - 2, 1, 1);
      final lastDate = DateTime(now.year + 2, 12, 31);

      final validInitial = normalizedSelected.isBefore(firstDate)
          ? firstDate
          : (normalizedSelected.isAfter(lastDate) ? lastDate : normalizedSelected);

      final picked = await showDatePicker(
        context: context,
        initialDate: validInitial,
        firstDate: firstDate,
        lastDate: lastDate,
        helpText: 'Selecione a Data da Hora Extra',
        cancelText: 'Cancelar',
        confirmText: 'Confirmar',
        builder: (context, child) {
          return Theme(
            data: Theme.of(context).copyWith(
              colorScheme: Theme.of(context).colorScheme.copyWith(
                primary: AppColors.primary,
                onPrimary: Colors.white,
                surface: AppColors.surface,
                onSurface: AppColors.textPrimary,
              ),
            ),
            child: child ?? const SizedBox.shrink(),
          );
        },
      );

      if (picked != null) {
        setState(() => _selectedDate = picked);
      }
    } catch (e) {
      debugPrint('Erro ao abrir DatePicker: $e');
    }
  }

  Future<void> _pickTime({required bool isStart}) async {
    try {
      final picked = await showTimePicker(
        context: context,
        initialTime: isStart ? _startTime : _endTime,
        helpText: isStart ? 'Horário de Início' : 'Horário de Término',
        cancelText: 'Cancelar',
        confirmText: 'Confirmar',
        builder: (context, child) {
          return Theme(
            data: Theme.of(context).copyWith(
              colorScheme: Theme.of(context).colorScheme.copyWith(
                primary: AppColors.primary,
                onPrimary: Colors.white,
                surface: AppColors.surface,
                onSurface: AppColors.textPrimary,
              ),
            ),
            child: child ?? const SizedBox.shrink(),
          );
        },
      );

      if (picked != null) {
        setState(() {
          if (isStart) {
            _startTime = picked;
          } else {
            _endTime = picked;
          }
        });
      }
    } catch (e) {
      debugPrint('Erro ao abrir TimePicker: $e');
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    if (_calculatedMinutes <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('O intervalo de horas extras precisa ser maior que zero minutos.'),
          backgroundColor: AppColors.rejected,
        ),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      final user = _authService.currentUser;
      final requesterName = widget.currentUserProfile?.name ?? user?.displayName ?? 'Colaborador';
      final requesterEmail = widget.currentUserProfile?.email ?? user?.email ?? '';

      final finalReason = _selectedReason.startsWith('Outro') && _customReasonController.text.isNotEmpty
          ? _customReasonController.text.trim()
          : _selectedReason;

      final newRequest = OvertimeRequestModel(
        id: '',
        requesterId: user?.uid ?? 'offline_user',
        requesterName: requesterName,
        requesterEmail: requesterEmail,
        employeeName: _employeeNameController.text.trim(),
        employeeRegistration: _registrationController.text.trim(),
        department: _selectedDepartment,
        date: DateTimeUtils.toIsoDate(_selectedDate),
        startTime: DateTimeUtils.formatTimeOfDay(_startTime),
        endTime: DateTimeUtils.formatTimeOfDay(_endTime),
        totalMinutes: _calculatedMinutes,
        overtimeType: _calculatedRate.overtimeType,
        reason: finalReason,
        notes: _notesController.text.trim().isNotEmpty ? _notesController.text.trim() : null,
        managerId: _selectedManager?.uid,
        managerName: _selectedManager?.name,
        managerEmail: _selectedManager?.email,
        status: AppConstants.statusPending,
        createdAt: DateTime.now(),
      );

      await _overtimeService.createRequest(newRequest);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Row(
              children: [
                Icon(Icons.check_circle, color: Colors.white),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Solicitação registrada com sucesso! (Salva com sincronização automática)',
                  ),
                ),
              ],
            ),
            backgroundColor: AppColors.approved,
            duration: Duration(seconds: 3),
          ),
        );
        Navigator.of(context).pop();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erro ao registrar solicitação: $e'),
            backgroundColor: AppColors.rejected,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final minutes = _calculatedMinutes;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Nova Solicitação de HE'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Banner informativo Offline Friendly
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.primaryContainer.withValues(alpha: 0.4),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.primaryLight.withValues(alpha: 0.3)),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.offline_bolt_rounded, color: AppColors.primary, size: 20),
                    SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Pode registrar mesmo sem internet! As horas serão salvas no aparelho e sincronizadas assim que houver sinal.',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.primaryDark,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // Seletor: Para mim vs Para Colega
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Quem realizará a hora extra?',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: ChoiceChip(
                              label: const Text('Para mim mesmo'),
                              selected: _isForSelf,
                              onSelected: (val) {
                                setState(() {
                                  _isForSelf = true;
                                  _validatedEmployee = null;
                                  _populateUserData();
                                });
                              },
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: ChoiceChip(
                              label: const Text('Outro Colaborador'),
                              selected: !_isForSelf,
                              onSelected: (val) {
                                setState(() {
                                  _isForSelf = false;
                                  _validatedEmployee = null;
                                  _employeeNameController.clear();
                                  _registrationController.clear();
                                });
                              },
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 12),

              // Dados do Funcionário
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Dados do Colaborador',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: AppColors.primaryDark,
                        ),
                      ),
                      const SizedBox(height: 12),
                      // 1. Nome do Colaborador
                      CustomTextField(
                        controller: _employeeNameController,
                        labelText: 'Nome do Colaborador',
                        hintText: _isForSelf ? 'Nome completo' : 'Digite para buscar pelo nome ou selecione...',
                        prefixIcon: Icons.person_outline,
                        readOnly: _isForSelf,
                        onChanged: _onColleagueNameChanged,
                        validator: (v) =>
                            v == null || v.trim().isEmpty ? 'Informe o nome' : null,
                      ),

                      // Sugestões interativas de busca por nome para colega
                      if (!_isForSelf && _showColleagueSuggestions && _colleagueNameSuggestions.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Container(
                          constraints: const BoxConstraints(maxHeight: 220),
                          decoration: BoxDecoration(
                            color: AppColors.surface,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: AppColors.primaryLight),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.08),
                                blurRadius: 8,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: ListView.separated(
                            shrinkWrap: true,
                            padding: const EdgeInsets.symmetric(vertical: 6),
                            itemCount: _colleagueNameSuggestions.length,
                            separatorBuilder: (_, _) => const Divider(height: 1),
                            itemBuilder: (context, index) {
                              final emp = _colleagueNameSuggestions[index];
                              return ListTile(
                                dense: true,
                                leading: CircleAvatar(
                                  radius: 16,
                                  backgroundColor: AppColors.primaryContainer,
                                  child: Text(
                                    (emp['name'] as String? ?? 'U')[0].toUpperCase(),
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                      color: AppColors.primary,
                                    ),
                                  ),
                                ),
                                title: Text(
                                  emp['name'] as String? ?? '',
                                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                                ),
                                subtitle: Text(
                                  'Matrícula: ${emp['registration']} • ${emp['cargo']} • ${emp['unit']}',
                                  style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
                                ),
                                trailing: const Icon(Icons.arrow_forward_ios_rounded, size: 12, color: AppColors.primary),
                                onTap: () => _selectColleague(emp),
                              );
                            },
                          ),
                        ),
                      ],
                      const SizedBox(height: 12),

                      // 2. Matrícula / Registro
                      CustomTextField(
                        controller: _registrationController,
                        labelText: 'Matrícula / Registro (Folha)',
                        hintText: 'Ex: 917, 139, 870',
                        prefixIcon: Icons.badge_outlined,
                        keyboardType: TextInputType.number,
                        readOnly: _isForSelf,
                        onChanged: _checkColleagueRegistration,
                        validator: (v) =>
                            v == null || v.trim().isEmpty ? 'Informe a matrícula' : null,
                      ),

                      if (!_isForSelf && _validatedEmployee != null) ...[
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: AppColors.approvedLight,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: AppColors.approved.withValues(alpha: 0.4)),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.verified_rounded, size: 20, color: AppColors.approved),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '✓ ${_validatedEmployee!['name']}',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.bold,
                                        color: AppColors.approved,
                                      ),
                                    ),
                                    Text(
                                      '${_validatedEmployee!['cargo']} • ${_validatedEmployee!['unit']}',
                                      style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ] else if (!_isForSelf && _employeeNameController.text.trim().isNotEmpty && _registrationController.text.trim().isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: AppColors.pendingLight,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: AppColors.pending.withValues(alpha: 0.4)),
                          ),
                          child: const Row(
                            children: [
                              Icon(Icons.info_outline_rounded, size: 20, color: AppColors.pending),
                              SizedBox(width: 8),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Colaborador Novo / Fora da Folha',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.bold,
                                        color: AppColors.pending,
                                      ),
                                    ),
                                    Text(
                                      'A solicitação será enviada normalmente e o Gestor/RH poderá conferir o cadastro na aprovação.',
                                      style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                      const SizedBox(height: 12),

                      const Text(
                        'Setor / Departamento',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 6),
                      DropdownButtonFormField<String>(
                        initialValue: _selectedDepartment,
                        items: AppConstants.departments.map((dep) {
                          return DropdownMenuItem(
                            value: dep,
                            child: Text(dep, style: const TextStyle(fontSize: 14)),
                          );
                        }).toList(),
                        onChanged: (val) {
                          if (val != null) {
                            setState(() {
                              _selectedDepartment = val;
                              _autoSelectSectorManager();
                            });
                          }
                        },
                        decoration: const InputDecoration(
                          prefixIcon: Icon(Icons.business_outlined, size: 20, color: AppColors.textSecondary),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 12),

              // Data e Horários
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Data & Horário da Hora Extra',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: AppColors.primaryDark,
                        ),
                      ),
                      const SizedBox(height: 14),

                      // Data Picker
                      Material(
                        color: Colors.transparent,
                        child: InkWell(
                          onTap: _pickDate,
                          borderRadius: BorderRadius.circular(12),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                            decoration: BoxDecoration(
                              border: Border.all(color: AppColors.primaryLight),
                              borderRadius: BorderRadius.circular(12),
                              color: AppColors.surfaceVariant.withValues(alpha: 0.5),
                            ),
                            child: Row(
                              children: [
                                const Icon(Icons.calendar_month_rounded, color: AppColors.primary, size: 24),
                                const SizedBox(width: 12),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      'Data da Hora Extra (Clique para alterar)',
                                      style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
                                    ),
                                    Text(
                                      DateTimeUtils.formatDate(_selectedDate),
                                      style: const TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.bold,
                                        color: AppColors.textPrimary,
                                      ),
                                    ),
                                  ],
                                ),
                                const Spacer(),
                                const Icon(Icons.edit_calendar_rounded, size: 20, color: AppColors.primary),
                              ],
                            ),
                          ),
                        ),
                      ),

                      const SizedBox(height: 14),

                      // Início e Fim
                      Row(
                        children: [
                          Expanded(
                            child: Material(
                              color: Colors.transparent,
                              child: InkWell(
                                onTap: () => _pickTime(isStart: true),
                                borderRadius: BorderRadius.circular(12),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                                  decoration: BoxDecoration(
                                    border: Border.all(color: AppColors.border),
                                    borderRadius: BorderRadius.circular(12),
                                    color: AppColors.surfaceVariant.withValues(alpha: 0.5),
                                  ),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      const Text('Início', style: TextStyle(fontSize: 11, color: AppColors.textSecondary)),
                                      const SizedBox(height: 2),
                                      Row(
                                        children: [
                                          const Icon(Icons.access_time_rounded, size: 16, color: AppColors.primary),
                                          const SizedBox(width: 6),
                                          Text(
                                            DateTimeUtils.formatTimeOfDay(_startTime),
                                            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Material(
                              color: Colors.transparent,
                              child: InkWell(
                                onTap: () => _pickTime(isStart: false),
                                borderRadius: BorderRadius.circular(12),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                                  decoration: BoxDecoration(
                                    border: Border.all(color: AppColors.border),
                                    borderRadius: BorderRadius.circular(12),
                                    color: AppColors.surfaceVariant.withValues(alpha: 0.5),
                                  ),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      const Text('Término', style: TextStyle(fontSize: 11, color: AppColors.textSecondary)),
                                      const SizedBox(height: 2),
                                      Row(
                                        children: [
                                          const Icon(Icons.access_time_filled_rounded, size: 16, color: AppColors.primary),
                                          const SizedBox(width: 6),
                                          Text(
                                            DateTimeUtils.formatTimeOfDay(_endTime),
                                            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 14),

                      // Total de horas calculado em tempo real
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: minutes > 0 ? AppColors.secondaryContainer.withValues(alpha: 0.5) : AppColors.rejectedLight,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              minutes > 0 ? Icons.timer_outlined : Icons.error_outline,
                              size: 20,
                              color: minutes > 0 ? AppColors.secondary : AppColors.rejected,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              minutes > 0
                                  ? 'Total Estimado: ${DateTimeUtils.formatMinutes(minutes)} (${DateTimeUtils.formatDecimalHours(minutes)})'
                                  : 'Horário de término deve ser diferente do início',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                                color: minutes > 0 ? AppColors.secondary : AppColors.rejected,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 12),

              // Tipo de Hora Extra (Cálculo Automático)
              Card(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: BorderSide(
                    color: _calculatedRate.percentage == 100
                        ? AppColors.pending.withValues(alpha: 0.4)
                        : AppColors.approved.withValues(alpha: 0.4),
                    width: 1.5,
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Row(
                            children: [
                              Icon(Icons.auto_awesome_rounded, size: 18, color: AppColors.primary),
                              SizedBox(width: 6),
                              Text(
                                'Tipo & Adicional de Hora Extra',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.bold,
                                  color: AppColors.primaryDark,
                                ),
                              ),
                            ],
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: _calculatedRate.percentage == 100
                                  ? AppColors.pendingLight
                                  : AppColors.approvedLight,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  _calculatedRate.percentage == 100
                                      ? Icons.star_rounded
                                      : Icons.check_circle_rounded,
                                  size: 14,
                                  color: _calculatedRate.percentage == 100
                                      ? AppColors.pending
                                      : AppColors.approved,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  _calculatedRate.rateLabel,
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                    color: _calculatedRate.percentage == 100
                                        ? AppColors.pending
                                        : AppColors.approved,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.surfaceVariant.withValues(alpha: 0.6),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _calculatedRate.overtimeType,
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              _calculatedRate.reasonExplanation,
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppColors.textSecondary,
                                height: 1.3,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (_calculatedRate.hasNightHours) ...[
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                            color: AppColors.primaryLight.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: AppColors.primaryLight.withValues(alpha: 0.4)),
                          ),
                          child: const Row(
                            children: [
                              Icon(Icons.nightlight_round, size: 14, color: AppColors.primaryDark),
                              SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  'Jornada noturna rural detectada (incide Adicional Noturno de 25% na folha).',
                                  style: TextStyle(fontSize: 11, color: AppColors.primaryDark, fontWeight: FontWeight.w600),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                      const SizedBox(height: 8),
                      const Row(
                        children: [
                          Icon(Icons.lock_clock_rounded, size: 13, color: AppColors.textTertiary),
                          SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              'Calculado automaticamente pelo sistema com base no dia e horários da jornada.',
                              style: TextStyle(fontSize: 10, color: AppColors.textTertiary, fontStyle: FontStyle.italic),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 12),

              // Motivo & Gestor
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Justificativa & Gestor Aprovador',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: AppColors.primaryDark,
                        ),
                      ),
                      const SizedBox(height: 12),

                      // Motivo Dropdown
                      const Text(
                        'Motivo da Hora Extra',
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 6),
                      DropdownButtonFormField<String>(
                        initialValue: _selectedReason,
                        isExpanded: true,
                        items: AppConstants.defaultReasons.map((reason) {
                          return DropdownMenuItem(
                            value: reason,
                            child: Text(
                              reason,
                              style: const TextStyle(fontSize: 13),
                              overflow: TextOverflow.ellipsis,
                            ),
                          );
                        }).toList(),
                        onChanged: (val) {
                          if (val != null) setState(() => _selectedReason = val);
                        },
                      ),

                      if (_selectedReason.startsWith('Outro')) ...[
                        const SizedBox(height: 12),
                        CustomTextField(
                          controller: _customReasonController,
                          labelText: 'Descreva o motivo',
                          hintText: 'Explique a necessidade da hora extra',
                          validator: (v) =>
                              v == null || v.trim().isEmpty ? 'Especifique o motivo' : null,
                        ),
                      ],

                      const SizedBox(height: 14),

                      // Gestor Seleção
                      if (_managersList.isNotEmpty) ...[
                        const Text(
                          'Gestor Aprovador',
                          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                        ),
                        const SizedBox(height: 6),
                        DropdownButtonFormField<UserProfileModel>(
                          initialValue: _selectedManager,
                          isExpanded: true,
                          items: _managersList.map((m) {
                            final isSameSector = m.department == _selectedDepartment;
                            return DropdownMenuItem(
                              value: m,
                              child: Row(
                                children: [
                                  if (isSameSector) ...[
                                    const Icon(Icons.star_rounded, size: 16, color: AppColors.primary),
                                    const SizedBox(width: 4),
                                  ],
                                  Expanded(
                                    child: Text(
                                      '${m.name} (${m.department})${isSameSector ? " • Gestor do Setor" : ""}',
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: isSameSector ? FontWeight.bold : FontWeight.normal,
                                        color: isSameSector ? AppColors.primaryDark : AppColors.textPrimary,
                                      ),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ),
                            );
                          }).toList(),
                          onChanged: (val) {
                            if (val != null) setState(() => _selectedManager = val);
                          },
                          decoration: const InputDecoration(
                            prefixIcon: Icon(Icons.supervisor_account, size: 20, color: AppColors.textSecondary),
                          ),
                        ),
                        const SizedBox(height: 14),
                      ],

                      // Observações opcionais
                      CustomTextField(
                        controller: _notesController,
                        labelText: 'Observações / Detalhes adicionais (Opcional)',
                        hintText: 'Ex: Número da OS, detalhes da tarefa ou cliente',
                        maxLines: 2,
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 20),

              // Botão de Enviar
              ElevatedButton(
                onPressed: _isLoading ? null : _submit,
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),
                child: _isLoading
                    ? const SizedBox(
                        height: 22,
                        width: 22,
                        child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.5),
                      )
                    : const Text(
                        'Enviar Solicitação de Hora Extra',
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                      ),
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }
}
