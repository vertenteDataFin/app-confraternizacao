import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_constants.dart';
import '../../../data/models/event_rsvp_model.dart';
import '../../../data/services/employee_validation_service.dart';
import '../../../data/services/event_rsvp_service.dart';
import 'rsvp_admin_dashboard_screen.dart';

class RsvpConfirmationScreen extends StatefulWidget {
  const RsvpConfirmationScreen({super.key});

  @override
  State<RsvpConfirmationScreen> createState() => _RsvpConfirmationScreenState();
}

class _RsvpConfirmationScreenState extends State<RsvpConfirmationScreen> {
  final _employeeService = EmployeeValidationService();
  final _rsvpService = EventRsvpService();

  final _searchController = TextEditingController();
  final _companionController = TextEditingController();
  final _phoneController = TextEditingController();
  final _reasonController = TextEditingController();

  Map<String, dynamic>? _selectedEmployee;
  List<Map<String, dynamic>> _suggestions = [];
  bool _isSearching = false;

  bool _isAttending = true;
  bool _hasCompanion = false;
  int _childrenCount = 0;
  bool _needsTransport = false;
  String _selectedTransport = AppConstants.transportPoints.first;
  String _selectedDietary = AppConstants.dietaryOptions.first;

  bool _isSaving = false;
  EventRsvpModel? _existingRsvp;

  @override
  void dispose() {
    _searchController.dispose();
    _companionController.dispose();
    _phoneController.dispose();
    _reasonController.dispose();
    super.dispose();
  }

  // Busca rápida por matrícula ou sugestão por nome
  Future<void> _onSearchChanged(String query) async {
    final clean = query.trim();
    if (clean.isEmpty) {
      setState(() {
        _suggestions = [];
        _isSearching = false;
      });
      return;
    }

    setState(() => _isSearching = true);

    // 1. Tenta correspondência direta por matrícula
    final directMatch = await _employeeService.findByRegistration(clean);
    if (directMatch != null && mounted) {
      setState(() {
        _suggestions = [directMatch];
        _isSearching = false;
      });
      return;
    }

    // 2. Busca sugestões por nome
    final suggestions = await _employeeService.searchByNameSuggestions(clean);
    if (mounted) {
      setState(() {
        _suggestions = suggestions;
        _isSearching = false;
      });
    }
  }

  Future<void> _selectEmployee(Map<String, dynamic> emp) async {
    setState(() {
      _selectedEmployee = emp;
      _searchController.text = '${emp['name']} (Mat: ${emp['registration']})';
      _suggestions = [];
    });

    final reg = emp['registration']?.toString() ?? '';
    final existing = await _rsvpService.getRsvpByRegistration(reg);

    if (mounted) {
      if (existing != null) {
        setState(() {
          _existingRsvp = existing;
          _isAttending = existing.isAttending;
          _hasCompanion = existing.hasCompanion;
          _companionController.text = existing.companionName ?? '';
          _childrenCount = existing.childrenCount;
          _needsTransport = existing.needsTransport;
          _selectedTransport = existing.transportLocation ?? AppConstants.transportPoints.first;
          _selectedDietary = existing.dietaryRestrictions ?? AppConstants.dietaryOptions.first;
          _phoneController.text = existing.phone ?? '';
          _reasonController.text = existing.notAttendingReason ?? '';
        });
      } else {
        setState(() {
          _existingRsvp = null;
          _isAttending = true;
          _hasCompanion = false;
          _companionController.clear();
          _childrenCount = 0;
          _needsTransport = false;
          _selectedTransport = AppConstants.transportPoints.first;
          _selectedDietary = AppConstants.dietaryOptions.first;
          _phoneController.clear();
          _reasonController.clear();
        });
      }
    }
  }

  void _clearSelectedEmployee() {
    setState(() {
      _selectedEmployee = null;
      _existingRsvp = null;
      _searchController.clear();
      _suggestions = [];
      _companionController.clear();
      _phoneController.clear();
      _reasonController.clear();
    });
  }

  Future<void> _submitRsvp() async {
    if (_selectedEmployee == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Por favor, selecione seu nome ou matrícula primeiro.'),
          backgroundColor: AppColors.rejected,
        ),
      );
      return;
    }

    if (_isAttending && _hasCompanion && _companionController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Por favor, informe o nome do seu acompanhante.'),
          backgroundColor: AppColors.pending,
        ),
      );
      return;
    }

    setState(() => _isSaving = true);

    try {
      final reg = _selectedEmployee!['registration']?.toString() ?? '';
      final rsvp = EventRsvpModel(
        id: reg,
        registration: reg,
        name: _selectedEmployee!['name']?.toString() ?? '',
        cargo: _selectedEmployee!['cargo']?.toString() ?? '',
        sector: _selectedEmployee!['sector']?.toString() ?? '',
        unit: _selectedEmployee!['unit']?.toString() ?? '',
        isAttending: _isAttending,
        notAttendingReason: !_isAttending ? _reasonController.text.trim() : null,
        hasCompanion: _isAttending && _hasCompanion,
        companionName: _isAttending && _hasCompanion ? _companionController.text.trim() : null,
        childrenCount: _isAttending ? _childrenCount : 0,
        needsTransport: _isAttending && _needsTransport,
        transportLocation: _isAttending && _needsTransport ? _selectedTransport : null,
        dietaryRestrictions: _isAttending ? _selectedDietary : null,
        phone: _phoneController.text.trim(),
        confirmedAt: DateTime.now(),
      );

      await _rsvpService.submitRsvp(rsvp);

      if (mounted) {
        setState(() {
          _isSaving = false;
        });

        _showConfirmationDialog(rsvp);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isSaving = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erro ao salvar confirmação: $e'),
            backgroundColor: AppColors.rejected,
          ),
        );
      }
    }
  }

  void _showConfirmationDialog(EventRsvpModel rsvp) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        contentPadding: const EdgeInsets.all(24),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: rsvp.isAttending
                    ? AppColors.approved.withValues(alpha: 0.15)
                    : AppColors.pending.withValues(alpha: 0.15),
                shape: BoxShape.circle,
              ),
              child: Icon(
                rsvp.isAttending ? Icons.celebration_rounded : Icons.check_circle_rounded,
                size: 48,
                color: rsvp.isAttending ? AppColors.approved : AppColors.pending,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              rsvp.isAttending ? 'Presença Confirmada!' : 'Resposta Registrada',
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: AppColors.primaryDark,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              rsvp.isAttending
                  ? 'Contamos com a sua presença, ${rsvp.name}! Seu convite digital foi emitido.'
                  : 'Obrigado por nos avisar, ${rsvp.name}. Esperamos contar com você na próxima!',
              style: const TextStyle(fontSize: 14, color: AppColors.textSecondary),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
            if (rsvp.isAttending) ...[
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.surfaceVariant.withValues(alpha: 0.6),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.border),
                ),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('Total de Pessoas:', style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                        Text(
                          '${rsvp.totalPartySize} (${rsvp.hasCompanion ? "1 colab. + 1 acompanhante" : "1 colaborador"}${rsvp.childrenCount > 0 ? " + ${rsvp.childrenCount} crianças" : ""})',
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                    if (rsvp.needsTransport) ...[
                      const SizedBox(height: 6),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('Ônibus / Ponto:', style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                          Text(
                            rsvp.transportLocation ?? '',
                            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.primary),
                          ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 6),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('Código de Convite:', style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                        Text(
                          'CONF-${rsvp.registration}',
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.primaryDark),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
            ],
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () => Navigator.of(ctx).pop(),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                child: const Text('Entendido', style: TextStyle(fontWeight: FontWeight.bold)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _promptAdminAccess() {
    final passController = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.lock_outline_rounded, color: AppColors.primary),
            SizedBox(width: 8),
            Text('Área da Organização / RH', style: TextStyle(fontSize: 16)),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Acesso restrito para conferência de métricas, listas de transporte e check-in da portaria.',
              style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: passController,
              obscureText: true,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Senha de Acesso (RH)',
                hintText: 'Digite a senha...',
                prefixIcon: Icon(Icons.key_rounded, size: 20),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Cancelar')),
          ElevatedButton(
            onPressed: () {
              // Senha padrão administrativa de fácil acesso para a equipe de RH
              if (passController.text.trim() == '2026' || passController.text.trim() == 'rh2026') {
                Navigator.of(ctx).pop();
                Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const RsvpAdminDashboardScreen()),
                );
              } else {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Senha incorreta.'),
                    backgroundColor: AppColors.rejected,
                  ),
                );
              }
            },
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary),
            child: const Text('Entrar'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final dateFormat = DateFormat("dd/MM/yyyy 'às' HH:mm", 'pt_BR');

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text(AppConstants.appName),
        centerTitle: false,
        actions: [
          IconButton(
            icon: const Icon(Icons.admin_panel_settings_outlined),
            tooltip: 'Área da Organização / RH',
            onPressed: _promptAdminAccess,
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: ListView(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
            children: [
              // BANNER PRINCIPAL FESTIVO
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [AppColors.primaryDark, AppColors.primary],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.primaryDark.withValues(alpha: 0.25),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(Icons.celebration_rounded, color: Colors.white, size: 28),
                        ),
                        const SizedBox(width: 14),
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                AppConstants.eventTitle,
                                style: TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white,
                                ),
                              ),
                              Text(
                                AppConstants.eventSubtitle,
                                style: TextStyle(
                                  fontSize: 13,
                                  color: Colors.white70,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final isWide = constraints.maxWidth >= 520;
                        final vertenteCard = _buildFarmEventCard(
                          farmName: 'Fazenda Vertente',
                          dateText: AppConstants.eventVertenteDate,
                        );
                        final pedraCard = _buildFarmEventCard(
                          farmName: 'Fazenda Pedra',
                          dateText: AppConstants.eventPedraDate,
                        );

                        if (isWide) {
                          return Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(child: vertenteCard),
                              const SizedBox(width: 10),
                              Expanded(child: pedraCard),
                            ],
                          );
                        }

                        return Column(
                          children: [
                            vertenteCard,
                            const SizedBox(height: 10),
                            pedraCard,
                          ],
                        );
                      },
                    ),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      decoration: BoxDecoration(
                        color: AppColors.pendingLight,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.pending.withValues(alpha: 0.5)),
                      ),
                      child: const Row(
                        children: [
                          Icon(Icons.campaign_rounded, color: AppColors.pending, size: 20),
                          SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              AppConstants.eventDeadlineNotice,
                              style: TextStyle(
                                color: AppColors.textPrimary,
                                fontSize: 12.5,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 20),

              // PASSO 1: IDENTIFICAÇÃO RÁPIDA PELA FOLHA
              Card(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: BorderSide(color: AppColors.border.withValues(alpha: 0.8)),
                ),
                elevation: 0,
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(6),
                            decoration: BoxDecoration(
                              color: AppColors.primaryContainer,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Icon(Icons.badge_rounded, size: 18, color: AppColors.primaryDark),
                          ),
                          const SizedBox(width: 10),
                          const Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '1. Identificação Rápida',
                                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
                                ),
                                Text(
                                  'Digite seu número de matrícula ou pesquise pelo seu nome:',
                                  style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),

                      if (_selectedEmployee == null) ...[
                        TextField(
                          controller: _searchController,
                          onChanged: _onSearchChanged,
                          decoration: InputDecoration(
                            hintText: 'Ex: 676 ou Agnaldo...',
                            prefixIcon: const Icon(Icons.search_rounded),
                            suffixIcon: _isSearching
                                ? const Padding(
                                    padding: EdgeInsets.all(12),
                                    child: SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
                                  )
                                : (_searchController.text.isNotEmpty
                                    ? IconButton(
                                        icon: const Icon(Icons.clear_rounded, size: 18),
                                        onPressed: () {
                                          _searchController.clear();
                                          setState(() => _suggestions = []);
                                        },
                                      )
                                    : null),
                          ),
                        ),

                        // Lista de sugestões em tempo real
                        if (_suggestions.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Container(
                            decoration: BoxDecoration(
                              color: AppColors.surface,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: AppColors.border),
                            ),
                            child: ListView.separated(
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              itemCount: _suggestions.length,
                              separatorBuilder: (_, _) => const Divider(height: 1),
                              itemBuilder: (context, idx) {
                                final emp = _suggestions[idx];
                                return ListTile(
                                  dense: true,
                                  leading: CircleAvatar(
                                    radius: 16,
                                    backgroundColor: AppColors.primaryContainer,
                                    child: Text(
                                      emp['name'] != null && (emp['name'] as String).isNotEmpty
                                          ? (emp['name'] as String)[0].toUpperCase()
                                          : 'C',
                                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.primaryDark),
                                    ),
                                  ),
                                  title: Text(
                                    emp['name'] ?? '',
                                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                                  ),
                                  subtitle: Text(
                                    'Mat: ${emp['registration']} • ${emp['cargo']} • ${emp['sector']} (${emp['unit']})',
                                    style: const TextStyle(fontSize: 11),
                                  ),
                                  trailing: const Icon(Icons.check_circle_outline_rounded, size: 18, color: AppColors.primary),
                                  onTap: () => _selectEmployee(emp),
                                );
                              },
                            ),
                          ),
                        ],
                      ] else ...[
                        // Card do colaborador selecionado e validado
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: AppColors.approved.withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: AppColors.approved.withValues(alpha: 0.4)),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  CircleAvatar(
                                    radius: 22,
                                    backgroundColor: AppColors.approved,
                                    child: const Icon(Icons.check_rounded, color: Colors.white, size: 22),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          _selectedEmployee!['name'] ?? '',
                                          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
                                        ),
                                        Text(
                                          'Matrícula: ${_selectedEmployee!['registration']} • ${_selectedEmployee!['cargo']}',
                                          style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                                        ),
                                        Text(
                                          '${_selectedEmployee!['sector']} • ${_selectedEmployee!['unit']}',
                                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.primaryDark),
                                        ),
                                      ],
                                    ),
                                  ),
                                  IconButton(
                                    icon: const Icon(Icons.change_circle_outlined, color: AppColors.textSecondary),
                                    tooltip: 'Trocar Colaborador',
                                    onPressed: _clearSelectedEmployee,
                                  ),
                                ],
                              ),
                              if (_existingRsvp != null) ...[
                                const SizedBox(height: 10),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                  decoration: BoxDecoration(
                                    color: AppColors.pending.withValues(alpha: 0.15),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Row(
                                    children: [
                                      const Icon(Icons.info_outline_rounded, size: 14, color: AppColors.pending),
                                      const SizedBox(width: 6),
                                      Expanded(
                                        child: Text(
                                          'Você já respondeu em ${dateFormat.format(_existingRsvp!.confirmedAt)}. Altere abaixo se desejar.',
                                          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: AppColors.pending),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 16),

              // PASSO 2: CONFIRMAÇÃO DE PRESENÇA (Apenas se colaborador estiver selecionado)
              if (_selectedEmployee != null) ...[
                Card(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                    side: BorderSide(color: AppColors.border.withValues(alpha: 0.8)),
                  ),
                  elevation: 0,
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(6),
                              decoration: BoxDecoration(
                                color: AppColors.primaryContainer,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: const Icon(Icons.how_to_reg_rounded, size: 18, color: AppColors.primaryDark),
                            ),
                            const SizedBox(width: 10),
                            const Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '2. Sua Confirmação',
                                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
                                  ),
                                  Text(
                                    'Você participará da festa de confraternização?',
                                    style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),

                        // Botões Sim / Não Grandes e Visuais
                        Row(
                          children: [
                            Expanded(
                              child: InkWell(
                                onTap: () => setState(() => _isAttending = true),
                                borderRadius: BorderRadius.circular(12),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 10),
                                  decoration: BoxDecoration(
                                    color: _isAttending
                                        ? AppColors.approved.withValues(alpha: 0.15)
                                        : AppColors.surfaceVariant.withValues(alpha: 0.5),
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: _isAttending ? AppColors.approved : AppColors.border,
                                      width: _isAttending ? 2 : 1,
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(
                                        _isAttending ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                                        color: _isAttending ? AppColors.approved : AppColors.textSecondary,
                                        size: 20,
                                      ),
                                      const SizedBox(width: 8),
                                      Text(
                                        'SIM, EU VOU! 🎉',
                                        style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 13,
                                          color: _isAttending ? AppColors.approved : AppColors.textPrimary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: InkWell(
                                onTap: () => setState(() => _isAttending = false),
                                borderRadius: BorderRadius.circular(12),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 10),
                                  decoration: BoxDecoration(
                                    color: !_isAttending
                                        ? AppColors.rejected.withValues(alpha: 0.15)
                                        : AppColors.surfaceVariant.withValues(alpha: 0.5),
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: !_isAttending ? AppColors.rejected : AppColors.border,
                                      width: !_isAttending ? 2 : 1,
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(
                                        !_isAttending ? Icons.cancel_rounded : Icons.radio_button_unchecked_rounded,
                                        color: !_isAttending ? AppColors.rejected : AppColors.textSecondary,
                                        size: 20,
                                      ),
                                      const SizedBox(width: 8),
                                      Text(
                                        'NÃO VOU PODER 😔',
                                        style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 12,
                                          color: !_isAttending ? AppColors.rejected : AppColors.textPrimary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),

                        // SE CONFIRMOU QUE VAI: OPÇÕES DE ACOMPANHANTE, TRANSPORTE E ALIMENTAÇÃO
                        if (_isAttending) ...[
                          const SizedBox(height: 20),
                          const Divider(height: 1),
                          const SizedBox(height: 16),

                          // ACOMPANHANTE
                          SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            title: const Text('Levará acompanhante (cônjuge/parceiro)?', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                            subtitle: const Text('Permitido 1 acompanhante por colaborador', style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                            value: _hasCompanion,
                            activeTrackColor: AppColors.primary,
                            onChanged: (val) => setState(() => _hasCompanion = val),
                          ),
                          if (_hasCompanion) ...[
                            const SizedBox(height: 6),
                            TextField(
                              controller: _companionController,
                              decoration: const InputDecoration(
                                labelText: 'Nome Completo do Acompanhante',
                                hintText: 'Digite o nome do seu acompanhante',
                                prefixIcon: Icon(Icons.person_outline_rounded, size: 20),
                              ),
                            ),
                            const SizedBox(height: 14),
                          ],

                          // FILHOS / CRIANÇAS
                          const SizedBox(height: 8),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('Crianças / Dependentes', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                                  Text('Crianças de até 12 anos', style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                                ],
                              ),
                              Row(
                                children: [
                                  IconButton(
                                    icon: const Icon(Icons.remove_circle_outline_rounded),
                                    onPressed: _childrenCount > 0 ? () => setState(() => _childrenCount--) : null,
                                  ),
                                  Text(
                                    '$_childrenCount',
                                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                                  ),
                                  IconButton(
                                    icon: const Icon(Icons.add_circle_outline_rounded),
                                    onPressed: _childrenCount < 6 ? () => setState(() => _childrenCount++) : null,
                                  ),
                                ],
                              ),
                            ],
                          ),

                          const SizedBox(height: 14),
                          const Divider(height: 1),
                          const SizedBox(height: 14),

                          // TRANSPORTE
                          SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            title: const Text('Precisa de transporte da empresa?', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                            subtitle: const Text('Ônibus / Van fretada com saída de pontos específicos', style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                            value: _needsTransport,
                            activeTrackColor: AppColors.primary,
                            onChanged: (val) => setState(() => _needsTransport = val),
                          ),
                          if (_needsTransport) ...[
                            const SizedBox(height: 6),
                            DropdownButtonFormField<String>(
                              initialValue: _selectedTransport,
                              decoration: const InputDecoration(
                                labelText: 'Ponto de Embarque Desejado',
                                prefixIcon: Icon(Icons.directions_bus_rounded, size: 20),
                              ),
                              items: AppConstants.transportPoints.map((point) {
                                return DropdownMenuItem(value: point, child: Text(point, style: const TextStyle(fontSize: 13)));
                              }).toList(),
                              onChanged: (val) {
                                if (val != null) setState(() => _selectedTransport = val);
                              },
                            ),
                            const SizedBox(height: 14),
                          ],

                          const Divider(height: 1),
                          const SizedBox(height: 14),

                          // RESTRIÇÕES ALIMENTARES
                          const Text('Restrição Alimentar ou Preferência:', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                          const SizedBox(height: 8),
                          DropdownButtonFormField<String>(
                            initialValue: _selectedDietary,
                            decoration: const InputDecoration(
                              labelText: 'Opção de Alimentação',
                              prefixIcon: Icon(Icons.restaurant_rounded, size: 20),
                            ),
                            items: AppConstants.dietaryOptions.map((opt) {
                              return DropdownMenuItem(value: opt, child: Text(opt, style: const TextStyle(fontSize: 13)));
                            }).toList(),
                            onChanged: (val) {
                              if (val != null) setState(() => _selectedDietary = val);
                            },
                          ),

                          const SizedBox(height: 14),

                          // WHATSAPP / TELEFONE
                          TextField(
                            controller: _phoneController,
                            keyboardType: TextInputType.phone,
                            decoration: const InputDecoration(
                              labelText: 'Telefone / WhatsApp para avisos (opcional)',
                              hintText: 'Ex: (16) 99999-9999',
                              prefixIcon: Icon(Icons.phone_outlined, size: 20),
                            ),
                          ),
                        ] else ...[
                          // SE NÃO VAI
                          const SizedBox(height: 16),
                          TextField(
                            controller: _reasonController,
                            maxLines: 2,
                            decoration: const InputDecoration(
                              labelText: 'Motivo (opcional)',
                              hintText: 'Ex: Compromisso familiar, viagem, escala...',
                            ),
                          ),
                        ],

                        const SizedBox(height: 24),

                        // BOTÃO SALVAR CONFIRMAÇÃO
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton.icon(
                            onPressed: _isSaving ? null : _submitRsvp,
                            icon: _isSaving
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                                  )
                                : const Icon(Icons.send_rounded, size: 20),
                            label: Text(
                              _isSaving
                                  ? 'Salvando...'
                                  : (_existingRsvp != null ? 'Atualizar Confirmação' : 'Confirmar Presença no Evento'),
                              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: _isAttending ? AppColors.approved : AppColors.primary,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFarmEventCard({
    required String farmName,
    required String dateText,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.location_on_rounded, color: Colors.white, size: 16),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Confraternização $farmName',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          _buildEventInfoRow(Icons.event_rounded, 'Data: $dateText'),
          const SizedBox(height: 4),
          _buildEventInfoRow(Icons.family_restroom_rounded, AppConstants.eventGuestsNote),
          const SizedBox(height: 4),
          _buildEventInfoRow(Icons.schedule_rounded, AppConstants.eventSchedule),
          const SizedBox(height: 4),
          _buildEventInfoRow(Icons.restaurant_rounded, AppConstants.eventBuffetNote),
        ],
      ),
    );
  }

  Widget _buildEventInfoRow(IconData icon, String text) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 1),
          child: Icon(icon, color: Colors.white70, size: 14),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12,
              fontWeight: FontWeight.w500,
              height: 1.3,
            ),
          ),
        ),
      ],
    );
  }
}
