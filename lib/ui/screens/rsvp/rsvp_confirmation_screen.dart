import 'dart:async';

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
  static const double _contentMaxWidth = 680;
  static const Color _festiveGold = Color(0xFFF2C94C);
  static const List<String> _monthAbbreviations = [
    'JAN', 'FEV', 'MAR', 'ABR', 'MAI', 'JUN', 'JUL', 'AGO', 'SET', 'OUT', 'NOV', 'DEZ',
  ];
  static final RegExp _eventDatePattern = RegExp(r'^(\d{2})/(\d{2})/\d{4}\s*\((.+)\)$');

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

  bool _isSaving = false;
  EventRsvpModel? _existingRsvp;

  // Quem não encontra o nome na lista informa nome e festa ("sem cadastro")
  final _selfNameController = TextEditingController();
  bool _showSelfRegister = false;
  String? _selfUnitGroup; // 'Pedra' ou 'Vertente'
  String? _selfError;
  bool _selfSaving = false;

  void _openSelfRegister() {
    final typed = _searchController.text.trim();
    setState(() {
      _showSelfRegister = true;
      _selfError = null;
      _suggestions = [];
      // Aproveita o que a pessoa já digitou, se não for um número de matrícula
      if (_selfNameController.text.isEmpty && int.tryParse(typed) == null) {
        _selfNameController.text = typed;
      }
    });
  }

  Future<void> _submitSelfRegister() async {
    final name = _selfNameController.text.trim();
    if (name.split(RegExp(r'\s+')).length < 2 || _selfUnitGroup == null) {
      setState(() => _selfError = 'Informe seu nome completo e escolha a sua festa.');
      return;
    }

    setState(() {
      _selfSaving = true;
      _selfError = null;
    });

    try {
      final emp = await _employeeService.addExtraEmployee(
        name: name,
        unitGroup: _selfUnitGroup!,
        selfRegistered: true,
      );
      if (!mounted) return;
      setState(() {
        _selfSaving = false;
        _showSelfRegister = false;
        _selfNameController.clear();
        _selfUnitGroup = null;
      });
      await _selectEmployee(emp);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _selfSaving = false;
        _selfError = e is StateError
            ? 'Esse nome já está na lista. Pesquise pelo seu nome no campo acima.'
            : 'Não foi possível continuar agora. Verifique a internet e tente de novo.';
      });
    }
  }

  @override
  void dispose() {
    _selfNameController.dispose();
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
      _searchController.text = emp['name']?.toString() ?? '';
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
        needsTransport: false,
        transportLocation: null,
        // O formulário não pergunta mais sobre alimentação; preserva o que já estava salvo.
        dietaryRestrictions: _isAttending ? _existingRsvp?.dietaryRestrictions : null,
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
            content: Text(
              e is TimeoutException
                  ? 'Não foi possível salvar agora. Verifique a internet e tente de novo.'
                  : 'Erro ao salvar confirmação: $e',
            ),
            duration: const Duration(seconds: 6),
            backgroundColor: AppColors.rejected,
          ),
        );
      }
    }
  }

  String _partyBreakdown({required bool hasCompanion, required int childrenCount}) {
    final parts = <String>['você'];
    if (hasCompanion) parts.add('1 acompanhante');
    if (childrenCount > 0) {
      parts.add('$childrenCount ${childrenCount == 1 ? "criança" : "crianças"}');
    }
    return parts.join(' + ');
  }

  void _showConfirmationDialog(EventRsvpModel rsvp) {
    final accent = rsvp.isAttending ? AppColors.approved : AppColors.pending;
    final accentLight = rsvp.isAttending ? AppColors.approvedLight : AppColors.pendingLight;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        contentPadding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 380),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(color: accentLight, shape: BoxShape.circle),
                child: Icon(
                  rsvp.isAttending ? Icons.celebration_rounded : Icons.check_circle_rounded,
                  size: 52,
                  color: accent,
                ),
              ),
              const SizedBox(height: 18),
              Text(
                rsvp.isAttending ? 'Presença Confirmada!' : 'Resposta Registrada',
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: AppColors.primaryDark,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                rsvp.isAttending
                    ? 'Contamos com a sua presença, ${rsvp.name}! Seu convite digital foi emitido.'
                    : 'Obrigado por nos avisar, ${rsvp.name}. Esperamos contar com você na próxima!',
                style: const TextStyle(fontSize: 15, height: 1.4, color: AppColors.textSecondary),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 20),
              if (rsvp.isAttending) ...[
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceVariant.withValues(alpha: 0.6),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'TOTAL DE PESSOAS',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.8,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${rsvp.totalPartySize} (${_partyBreakdown(hasCompanion: rsvp.hasCompanion, childrenCount: rsvp.childrenCount)})',
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
              ],
              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  child: const Text('Entendido', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                ),
              ),
            ],
          ),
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
              'Acesso restrito para conferência de confirmações, lista de presença e resumo para o buffet.',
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
    return Scaffold(
      backgroundColor: AppColors.background,
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          _buildHero(),
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: _contentMaxWidth),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 20, 16, 32),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildIdentificationCard(),
                    if (_selectedEmployee != null) ...[
                      const SizedBox(height: 16),
                      _buildConfirmationCard(),
                    ],
                    const SizedBox(height: 24),
                    const Text(
                      'Agropecuária Vertente',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.4,
                        color: AppColors.textTertiary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // CABEÇALHO DO EVENTO
  // ---------------------------------------------------------------------------

  Widget _buildHero() {
    return ClipRRect(
      borderRadius: const BorderRadius.vertical(bottom: Radius.circular(28)),
      child: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [AppColors.primaryDark, AppColors.primary],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: Stack(
          children: [
            Positioned(top: -70, right: -50, child: _buildHeroCircle(200, 0.07)),
            Positioned(bottom: -60, left: -40, child: _buildHeroCircle(160, 0.05)),
            SafeArea(
              bottom: false,
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: _contentMaxWidth),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 22),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.celebration_rounded, color: _festiveGold, size: 20),
                            const SizedBox(width: 8),
                            const Expanded(
                              child: Text(
                                'AGROPECUÁRIA VERTENTE',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 1.4,
                                  color: Colors.white70,
                                ),
                              ),
                            ),
                            IconButton(
                              icon: const Icon(Icons.admin_panel_settings_outlined),
                              color: Colors.white70,
                              tooltip: 'Área da Organização / RH',
                              onPressed: _promptAdminAccess,
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        const Text(
                          AppConstants.eventTitle,
                          style: TextStyle(
                            fontSize: 28,
                            height: 1.15,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          AppConstants.eventSubtitle,
                          style: TextStyle(fontSize: 15, color: Colors.white70),
                        ),
                        const SizedBox(height: 20),
                        LayoutBuilder(
                          builder: (context, constraints) {
                            final vertenteCard = _buildFarmEventCard(
                              farmName: 'Fazenda Vertente',
                              dateText: AppConstants.eventVertenteDate,
                            );
                            final pedraCard = _buildFarmEventCard(
                              farmName: 'Fazenda Pedra',
                              dateText: AppConstants.eventPedraDate,
                            );

                            if (constraints.maxWidth >= 520) {
                              return Row(
                                children: [
                                  Expanded(child: vertenteCard),
                                  const SizedBox(width: 12),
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
                        const SizedBox(height: 14),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: Colors.white.withValues(alpha: 0.16)),
                          ),
                          child: Column(
                            children: [
                              _buildEventInfoRow(Icons.schedule_rounded, AppConstants.eventSchedule),
                              const SizedBox(height: 8),
                              _buildEventInfoRow(Icons.restaurant_rounded, AppConstants.eventBuffetNote),
                              const SizedBox(height: 8),
                              _buildEventInfoRow(Icons.family_restroom_rounded, AppConstants.eventGuestsNote),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                          decoration: BoxDecoration(
                            color: AppColors.pendingLight,
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: const Row(
                            children: [
                              Icon(Icons.campaign_rounded, color: AppColors.pending, size: 22),
                              SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  AppConstants.eventDeadlineNotice,
                                  style: TextStyle(
                                    color: AppColors.textPrimary,
                                    fontSize: 14,
                                    height: 1.3,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeroCircle(double size, double alpha) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: alpha),
        shape: BoxShape.circle,
      ),
    );
  }

  Widget _buildFarmEventCard({
    required String farmName,
    required String dateText,
  }) {
    // dateText segue o formato "19/12/2026 (Sábado)"; se mudar, mostra o texto inteiro.
    final match = _eventDatePattern.firstMatch(dateText.trim());
    final monthIndex = match != null ? (int.tryParse(match.group(2)!) ?? 0) - 1 : -1;
    final hasParsedDate = match != null && monthIndex >= 0 && monthIndex < 12;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.12),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 58,
            padding: const EdgeInsets.symmetric(vertical: 8),
            decoration: BoxDecoration(
              color: AppColors.primaryContainer,
              borderRadius: BorderRadius.circular(12),
            ),
            child: hasParsedDate
                ? Column(
                    children: [
                      Text(
                        match.group(1)!,
                        style: const TextStyle(
                          fontSize: 24,
                          height: 1.1,
                          fontWeight: FontWeight.w800,
                          color: AppColors.primaryDark,
                        ),
                      ),
                      Text(
                        _monthAbbreviations[monthIndex],
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1,
                          color: AppColors.primary,
                        ),
                      ),
                    ],
                  )
                : const Icon(Icons.event_rounded, color: AppColors.primaryDark, size: 28),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  farmName,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  hasParsedDate ? match.group(3)! : dateText,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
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
          child: Icon(icon, color: _festiveGold, size: 18),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 14,
              fontWeight: FontWeight.w500,
              height: 1.3,
            ),
          ),
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // BLOCOS REUTILIZÁVEIS
  // ---------------------------------------------------------------------------

  Widget _buildSectionCard({required Widget child}) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border.withValues(alpha: 0.7)),
        boxShadow: [
          BoxShadow(
            color: AppColors.primaryDark.withValues(alpha: 0.05),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: child,
    );
  }

  Widget _buildStepHeader({
    required String number,
    required String title,
    required String subtitle,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 34,
          height: 34,
          alignment: Alignment.center,
          decoration: const BoxDecoration(color: AppColors.primary, shape: BoxShape.circle),
          child: Text(
            number,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Colors.white),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.textPrimary),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: const TextStyle(fontSize: 14, height: 1.3, color: AppColors.textSecondary),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildOptionBox({required Widget child}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.surfaceVariant.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border.withValues(alpha: 0.7)),
      ),
      child: child,
    );
  }

  String _initialOf(dynamic name) {
    final text = name?.toString().trim() ?? '';
    return text.isNotEmpty ? text[0].toUpperCase() : 'C';
  }

  // ---------------------------------------------------------------------------
  // PASSO 1: IDENTIFICAÇÃO
  // ---------------------------------------------------------------------------

  Widget _buildIdentificationCard() {
    return _buildSectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildStepHeader(
            number: '1',
            title: 'Quem é você?',
            subtitle: 'Digite seu número de matrícula ou pesquise pelo seu nome.',
          ),
          const SizedBox(height: 16),
          if (_selectedEmployee == null) ...[
            TextField(
              controller: _searchController,
              onChanged: _onSearchChanged,
              style: const TextStyle(fontSize: 16),
              decoration: InputDecoration(
                hintText: 'Ex: 676 ou Agnaldo...',
                hintStyle: const TextStyle(fontSize: 16, color: AppColors.textTertiary),
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: _isSearching
                    ? const Padding(
                        padding: EdgeInsets.all(14),
                        child: SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
                      )
                    : (_searchController.text.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear_rounded, size: 20),
                            tooltip: 'Limpar',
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
              const SizedBox(height: 10),
              Container(
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.border),
                ),
                child: Material(
                  color: Colors.transparent,
                  child: ListView.separated(
                    shrinkWrap: true,
                    padding: EdgeInsets.zero,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: _suggestions.length,
                    separatorBuilder: (_, _) => const Divider(height: 1),
                    itemBuilder: (context, idx) {
                      final emp = _suggestions[idx];
                      return ListTile(
                        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                        leading: CircleAvatar(
                          radius: 20,
                          backgroundColor: AppColors.primaryContainer,
                          child: Text(
                            _initialOf(emp['name']),
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                              color: AppColors.primaryDark,
                            ),
                          ),
                        ),
                        title: Text(
                          emp['name']?.toString() ?? '',
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                        ),
                        trailing: const Icon(Icons.chevron_right_rounded, color: AppColors.primary),
                        onTap: () => _selectEmployee(emp),
                      );
                    },
                  ),
                ),
              ),
            ],

            const SizedBox(height: 8),
            if (!_showSelfRegister)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: _openSelfRegister,
                  icon: const Icon(Icons.person_add_alt_1_rounded, size: 20),
                  label: const Text('Não encontrei meu nome'),
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.primaryDark,
                    textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                  ),
                ),
              )
            else
              _buildSelfRegisterForm(),
          ] else
            _buildSelectedEmployee(),
        ],
      ),
    );
  }

  Widget _buildSelfRegisterForm() {
    return Container(
      margin: const EdgeInsets.only(top: 4),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surfaceVariant.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Não achou seu nome?',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppColors.textPrimary),
          ),
          const SizedBox(height: 2),
          const Text(
            'Escreva seu nome completo e escolha a sua festa.',
            style: TextStyle(fontSize: 14, color: AppColors.textSecondary),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _selfNameController,
            textCapitalization: TextCapitalization.words,
            style: const TextStyle(fontSize: 16),
            decoration: const InputDecoration(
              hintText: 'Nome completo',
              contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 16),
              prefixIcon: Icon(Icons.person_outline_rounded),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              for (final unit in const ['Pedra', 'Vertente']) ...[
                if (unit != 'Pedra') const SizedBox(width: 10),
                Expanded(
                  child: Material(
                    color: _selfUnitGroup == unit ? AppColors.primary : AppColors.surface,
                    borderRadius: BorderRadius.circular(14),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () => setState(() => _selfUnitGroup = unit),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: _selfUnitGroup == unit ? AppColors.primary : AppColors.border,
                          ),
                        ),
                        child: Column(
                          children: [
                            Text(
                              'Fazenda $unit',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                                color: _selfUnitGroup == unit ? Colors.white : AppColors.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              unit == 'Pedra' ? AppConstants.eventPedraDate : AppConstants.eventVertenteDate,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 12,
                                color: _selfUnitGroup == unit
                                    ? Colors.white.withValues(alpha: 0.9)
                                    : AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
          if (_selfError != null) ...[
            const SizedBox(height: 10),
            Text(
              _selfError!,
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.rejected),
            ),
          ],
          const SizedBox(height: 12),
          Row(
            children: [
              TextButton(
                onPressed: _selfSaving ? null : () => setState(() => _showSelfRegister = false),
                child: const Text('Voltar'),
              ),
              const Spacer(),
              ElevatedButton(
                onPressed: _selfSaving ? null : _submitSelfRegister,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
                child: Text(
                  _selfSaving ? 'Aguarde...' : 'Continuar',
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSelectedEmployee() {
    final dateFormat = DateFormat("dd/MM/yyyy 'às' HH:mm", 'pt_BR');
    final emp = _selectedEmployee!;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.approvedLight.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.approved.withValues(alpha: 0.4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const CircleAvatar(
                radius: 24,
                backgroundColor: AppColors.approved,
                child: Icon(Icons.check_rounded, color: Colors.white, size: 26),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  emp['name']?.toString() ?? '',
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: _clearSelectedEmployee,
              icon: const Icon(Icons.swap_horiz_rounded, size: 20),
              label: const Text('Não sou eu, trocar'),
              style: TextButton.styleFrom(
                foregroundColor: AppColors.primaryDark,
                textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
              ),
            ),
          ),
          if (_existingRsvp != null) ...[
            const SizedBox(height: 4),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: AppColors.pendingLight,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  const Icon(Icons.info_outline_rounded, size: 18, color: AppColors.pending),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Você já respondeu em ${dateFormat.format(_existingRsvp!.confirmedAt)}. Altere abaixo se desejar.',
                      style: const TextStyle(
                        fontSize: 13,
                        height: 1.3,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // PASSO 2: CONFIRMAÇÃO
  // ---------------------------------------------------------------------------

  Widget _buildConfirmationCard() {
    final partySize = 1 + (_hasCompanion ? 1 : 0) + _childrenCount;

    return _buildSectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildStepHeader(
            number: '2',
            title: 'Você vai à festa?',
            subtitle: 'Escolha uma opção para confirmar sua resposta.',
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _buildChoiceTile(
                  selected: _isAttending,
                  color: AppColors.approved,
                  lightColor: AppColors.approvedLight,
                  icon: Icons.celebration_rounded,
                  label: 'Sim, eu vou!',
                  onTap: () => setState(() => _isAttending = true),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildChoiceTile(
                  selected: !_isAttending,
                  color: AppColors.rejected,
                  lightColor: AppColors.rejectedLight,
                  icon: Icons.event_busy_rounded,
                  label: 'Não vou poder',
                  onTap: () => setState(() => _isAttending = false),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          AnimatedSize(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOut,
            alignment: Alignment.topCenter,
            child: _isAttending ? _buildAttendingDetails(partySize) : _buildNotAttendingDetails(),
          ),
          const SizedBox(height: 22),
          SizedBox(
            width: double.infinity,
            height: 56,
            child: ElevatedButton.icon(
              onPressed: _isSaving ? null : _submitRsvp,
              icon: _isSaving
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                    )
                  : const Icon(Icons.send_rounded, size: 20),
              label: Text(
                _isSaving
                    ? 'Salvando...'
                    : (_existingRsvp != null
                        ? 'Atualizar Confirmação'
                        : (_isAttending ? 'Confirmar Presença' : 'Enviar Resposta')),
                style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: _isAttending ? AppColors.approved : AppColors.primary,
                foregroundColor: Colors.white,
                padding: EdgeInsets.zero,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildChoiceTile({
    required bool selected,
    required Color color,
    required Color lightColor,
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 8),
          decoration: BoxDecoration(
            color: selected ? lightColor : AppColors.surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: selected ? color : AppColors.border, width: 2),
          ),
          child: Column(
            children: [
              Icon(icon, size: 34, color: selected ? color : AppColors.textTertiary),
              const SizedBox(height: 8),
              Text(
                label,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: selected ? color : AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 6),
              Icon(
                selected ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                size: 20,
                color: selected ? color : AppColors.border,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAttendingDetails(int partySize) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // ACOMPANHANTE
        _buildOptionBox(
          child: Column(
            children: [
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text(
                  'Vou levar acompanhante',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
                ),
                subtitle: const Text(
                  'Cônjuge ou parceiro(a) • 1 por colaborador',
                  style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
                ),
                value: _hasCompanion,
                activeTrackColor: AppColors.primary,
                onChanged: (val) => setState(() => _hasCompanion = val),
              ),
              AnimatedSize(
                duration: const Duration(milliseconds: 180),
                curve: Curves.easeOut,
                alignment: Alignment.topCenter,
                child: _hasCompanion
                    ? Padding(
                        padding: const EdgeInsets.only(top: 6, bottom: 6),
                        child: TextField(
                          controller: _companionController,
                          textCapitalization: TextCapitalization.words,
                          style: const TextStyle(fontSize: 16),
                          decoration: const InputDecoration(
                            labelText: 'Nome completo do acompanhante',
                            prefixIcon: Icon(Icons.person_outline_rounded, size: 22),
                          ),
                        ),
                      )
                    : const SizedBox(width: double.infinity),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // FILHOS / CRIANÇAS
        _buildOptionBox(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(
              children: [
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Crianças / Dependentes',
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
                      ),
                      SizedBox(height: 2),
                      Text(
                        'Crianças de até 12 anos',
                        style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                _buildStepperButton(
                  icon: Icons.remove_rounded,
                  tooltip: 'Diminuir',
                  onPressed: _childrenCount > 0 ? () => setState(() => _childrenCount--) : null,
                ),
                SizedBox(
                  width: 40,
                  child: Text(
                    '$_childrenCount',
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: AppColors.textPrimary),
                  ),
                ),
                _buildStepperButton(
                  icon: Icons.add_rounded,
                  tooltip: 'Aumentar',
                  onPressed: _childrenCount < 6 ? () => setState(() => _childrenCount++) : null,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),

        // WHATSAPP / TELEFONE
        TextField(
          controller: _phoneController,
          keyboardType: TextInputType.phone,
          style: const TextStyle(fontSize: 16),
          decoration: const InputDecoration(
            labelText: 'Telefone / WhatsApp para avisos (opcional)',
            hintText: 'Ex: (16) 99999-9999',
            prefixIcon: Icon(Icons.phone_outlined, size: 22),
          ),
        ),
        const SizedBox(height: 16),

        // RESUMO DO GRUPO
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: AppColors.primaryContainer.withValues(alpha: 0.55),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            children: [
              const Icon(Icons.groups_rounded, color: AppColors.primaryDark, size: 26),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      partySize == 1 ? 'Total: 1 pessoa' : 'Total: $partySize pessoas',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: AppColors.primaryDark,
                      ),
                    ),
                    Text(
                      _partyBreakdown(hasCompanion: _hasCompanion, childrenCount: _childrenCount),
                      style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildNotAttendingDetails() {
    return TextField(
      controller: _reasonController,
      maxLines: 2,
      textCapitalization: TextCapitalization.sentences,
      style: const TextStyle(fontSize: 16),
      decoration: const InputDecoration(
        labelText: 'Motivo (opcional)',
        hintText: 'Ex: Compromisso familiar, viagem, escala...',
        alignLabelWithHint: true,
      ),
    );
  }

  Widget _buildStepperButton({
    required IconData icon,
    required String tooltip,
    required VoidCallback? onPressed,
  }) {
    return IconButton.filledTonal(
      onPressed: onPressed,
      icon: Icon(icon),
      tooltip: tooltip,
      constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
      style: IconButton.styleFrom(
        backgroundColor: AppColors.primaryContainer,
        foregroundColor: AppColors.primaryDark,
        disabledBackgroundColor: AppColors.surfaceVariant,
        disabledForegroundColor: AppColors.textTertiary,
      ),
    );
  }
}
