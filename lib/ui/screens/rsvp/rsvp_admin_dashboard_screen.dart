import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_constants.dart';
import '../../../data/models/event_rsvp_model.dart';
import '../../../data/services/employee_validation_service.dart';
import '../../../data/services/event_rsvp_service.dart';

class _EmployeeRsvpEntry {
  final String registration;
  final String name;
  final String cargo;
  final String sector;
  final String unit;
  final String regional;
  final EventRsvpModel? rsvp;

  const _EmployeeRsvpEntry({
    required this.registration,
    required this.name,
    required this.cargo,
    required this.sector,
    required this.unit,
    required this.regional,
    this.rsvp,
  });

  bool get hasResponded => rsvp != null;
  bool get isAttending => rsvp != null && rsvp!.isAttending;
  bool get isDeclined => rsvp != null && !rsvp!.isAttending;
  bool get isPending => rsvp == null;

  /// Agrupa em Unidade Pedra ou Unidade Vertente
  String get unitGroup {
    final regLower = regional.toLowerCase();
    final unitLower = unit.toLowerCase();
    if (regLower.contains('pedra') || unitLower.contains('pedra')) {
      return 'Pedra';
    }
    return 'Vertente';
  }
}

class RsvpAdminDashboardScreen extends StatefulWidget {
  const RsvpAdminDashboardScreen({super.key});

  @override
  State<RsvpAdminDashboardScreen> createState() => _RsvpAdminDashboardScreenState();
}

class _RsvpAdminDashboardScreenState extends State<RsvpAdminDashboardScreen> {
  final _rsvpService = EventRsvpService();
  final _employeeService = EmployeeValidationService();
  final _searchController = TextEditingController();

  List<Map<String, dynamic>> _allEmployees = [];
  bool _isLoadingEmployees = true;

  String _searchQuery = '';
  String _selectedStatusFilter = 'Todos';
  String _selectedUnitFilter = 'Todas'; // Todas, Pedra, Vertente
  String _selectedSectorFilter = 'Todos';

  bool _isPedraExpanded = true;
  bool _isVertenteExpanded = true;

  @override
  void initState() {
    super.initState();
    _loadEmployees();
  }

  Future<void> _loadEmployees() async {
    final employees = await _employeeService.getAllActiveEmployees();
    if (mounted) {
      setState(() {
        _allEmployees = employees;
        _isLoadingEmployees = false;
      });
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  String _normalize(String text) {
    var str = text.toLowerCase().trim();
    const withDia = 'ÀÁÂÃÄÅàáâãäåÒÓÔÕÕÖØòóôõöøÈÉÊËèéêëðÇçÐÌÍÎÏìíîïÙÚÛÜùúûüÑñŠšŸÿýŽž';
    const withoutDia = 'AAAAAAaaaaaaOOOOOOOooooooEEEEeeeeoCcDIIIIiiiiUUUUuuuuNnSsYyyZz';
    for (int i = 0; i < withDia.length; i++) {
      str = str.replaceAll(withDia[i], withoutDia[i]);
    }
    return str;
  }

  String _normalizeReg(String reg) {
    final clean = reg.trim();
    final intVal = int.tryParse(clean);
    return intVal != null ? intVal.toString() : clean;
  }

  List<_EmployeeRsvpEntry> _buildMergedEntries(List<EventRsvpModel> allRsvps) {
    final Map<String, EventRsvpModel> rsvpByReg = {};
    for (final rsvp in allRsvps) {
      rsvpByReg[_normalizeReg(rsvp.registration)] = rsvp;
    }

    final Set<String> matchedRegs = {};
    final List<_EmployeeRsvpEntry> entries = [];

    for (final emp in _allEmployees) {
      final reg = emp['registration']?.toString() ?? '';
      final normReg = _normalizeReg(reg);
      final rsvp = rsvpByReg[normReg];
      if (rsvp != null) {
        matchedRegs.add(normReg);
      }

      entries.add(
        _EmployeeRsvpEntry(
          registration: reg,
          name: emp['name']?.toString() ?? '',
          cargo: emp['cargo']?.toString() ?? '',
          sector: emp['sector']?.toString() ?? '',
          unit: emp['unit']?.toString() ?? '',
          regional: emp['regional']?.toString() ?? '',
          rsvp: rsvp,
        ),
      );
    }

    // Inclui eventuais respostas no Firestore cuja matrícula não conste no JSON
    for (final rsvp in allRsvps) {
      final normReg = _normalizeReg(rsvp.registration);
      if (!matchedRegs.contains(normReg)) {
        entries.add(
          _EmployeeRsvpEntry(
            registration: rsvp.registration,
            name: rsvp.name,
            cargo: rsvp.cargo,
            sector: rsvp.sector,
            unit: rsvp.unit,
            regional: rsvp.unit,
            rsvp: rsvp,
          ),
        );
      }
    }

    // Ordena em ordem alfabética (A-Z) ignorando acentos e caixa
    entries.sort((a, b) => _normalize(a.name).compareTo(_normalize(b.name)));
    return entries;
  }

  void _exportSummaryToClipboard(List<_EmployeeRsvpEntry> entries) {
    final confirmed = entries.where((e) => e.isAttending).toList();
    final declined = entries.where((e) => e.isDeclined).toList();
    final pending = entries.where((e) => e.isPending).toList();

    final companions = confirmed.where((e) => e.rsvp!.hasCompanion).length;
    final children = confirmed.fold<int>(0, (sum, e) => sum + e.rsvp!.childrenCount);
    final totalPeople = confirmed.length + companions + children;
    final busUsers = confirmed.where((e) => e.rsvp!.needsTransport).length;

    final pedraAll = entries.where((e) => e.unitGroup == 'Pedra').toList();
    final vertenteAll = entries.where((e) => e.unitGroup == 'Vertente').toList();

    // Transporte por ponto
    final Map<String, int> busByPoint = {};
    for (final e in confirmed.where((e) => e.rsvp!.needsTransport)) {
      final r = e.rsvp!;
      final point = r.transportLocation ?? 'Não especificado';
      final passengers = 1 + (r.hasCompanion ? 1 : 0) + r.childrenCount;
      busByPoint[point] = (busByPoint[point] ?? 0) + passengers;
    }

    final buffer = StringBuffer();
    buffer.writeln('====================================');
    buffer.writeln('📊 RESUMO DA CONFRATERNIZAÇÃO 2026');
    buffer.writeln('====================================');
    buffer.writeln('Data do Relatório: ${DateFormat("dd/MM/yyyy HH:mm").format(DateTime.now())}');
    buffer.writeln('Total de Colaboradores na Folha: ${entries.length}');
    buffer.writeln('');
    buffer.writeln('👥 STATUS GERAL:');
    buffer.writeln('• Confirmaram que VÃO: ${confirmed.length}');
    buffer.writeln('• Confirmaram que NÃO VÃO: ${declined.length}');
    buffer.writeln('• Ainda NÃO CONFIRMARAM: ${pending.length}');
    buffer.writeln('• Acompanhantes (Adultos): $companions');
    buffer.writeln('• Crianças / Dependentes: $children');
    buffer.writeln('➡️ TOTAL ESTIMADO NO EVENTO: $totalPeople pessoas');
    buffer.writeln('');
    buffer.writeln('🏡 POR UNIDADE:');
    buffer.writeln(
      '• Unidade Pedra (${pedraAll.length}): ${pedraAll.where((e) => e.isAttending).length} vão | ${pedraAll.where((e) => e.isDeclined).length} não vão | ${pedraAll.where((e) => e.isPending).length} pendentes',
    );
    buffer.writeln(
      '• Unidade Vertente (${vertenteAll.length}): ${vertenteAll.where((e) => e.isAttending).length} vão | ${vertenteAll.where((e) => e.isDeclined).length} não vão | ${vertenteAll.where((e) => e.isPending).length} pendentes',
    );
    buffer.writeln('');
    buffer.writeln('🚌 LOGÍSTICA DE TRANSPORTE:');
    buffer.writeln(
      '• Total de Passageiros de Ônibus: $busUsers colaboradores (${busByPoint.values.fold<int>(0, (s, c) => s + c)} pessoas com acompanhantes)',
    );
    busByPoint.forEach((point, count) {
      buffer.writeln('  - $point: $count pessoas');
    });
    buffer.writeln('');
    buffer.writeln('🥗 ALIMENTAÇÃO ESPECIAL:');
    final dietary = confirmed.where(
      (e) => e.rsvp!.dietaryRestrictions != null && e.rsvp!.dietaryRestrictions != 'Nenhuma',
    );
    if (dietary.isEmpty) {
      buffer.writeln('• Nenhuma restrição alimentar informada');
    } else {
      for (final e in dietary) {
        buffer.writeln('• ${e.name} (${e.unitGroup} - ${e.sector}): ${e.rsvp!.dietaryRestrictions}');
      }
    }
    buffer.writeln('====================================');

    Clipboard.setData(ClipboardData(text: buffer.toString()));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Resumo copiado para a área de transferência! Pronto para enviar no WhatsApp ou e-mail.'),
        backgroundColor: AppColors.approved,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Painel da Organização (RH)'),
        actions: [
          IconButton(
            icon: const Icon(Icons.share_rounded),
            tooltip: 'Copiar Resumo Consolidado',
            onPressed: () async {
              final stream = _rsvpService.getAllRsvpsStream();
              final firstList = await stream.first;
              final entries = _buildMergedEntries(firstList);
              _exportSummaryToClipboard(entries);
            },
          ),
        ],
      ),
      body: StreamBuilder<List<EventRsvpModel>>(
        stream: _rsvpService.getAllRsvpsStream(),
        builder: (context, snapshot) {
          if (_isLoadingEmployees || snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          final allRsvps = snapshot.data ?? [];
          final allEntries = _buildMergedEntries(allRsvps);

          final confirmedEntries = allEntries.where((e) => e.isAttending).toList();
          final declinedEntries = allEntries.where((e) => e.isDeclined).toList();
          final pendingEntries = allEntries.where((e) => e.isPending).toList();

          final companions = confirmedEntries.where((e) => e.rsvp!.hasCompanion).length;
          final children = confirmedEntries.fold<int>(0, (sum, e) => sum + e.rsvp!.childrenCount);
          final totalHeadcount = confirmedEntries.length + companions + children;
          final busPassTotal = confirmedEntries.where((e) => e.rsvp!.needsTransport).fold<int>(
                0,
                (sum, e) => sum + 1 + (e.rsvp!.hasCompanion ? 1 : 0) + e.rsvp!.childrenCount,
              );
          final checkedInCount = confirmedEntries.where((e) => e.rsvp!.checkedIn).length;

          final totalPedra = allEntries.where((e) => e.unitGroup == 'Pedra').length;
          final totalVertente = allEntries.where((e) => e.unitGroup == 'Vertente').length;

          // Aplicação dos filtros mantendo a ordem alfabética
          final filtered = allEntries.where((e) {
            if (_selectedUnitFilter != 'Todas' && e.unitGroup != _selectedUnitFilter) {
              return false;
            }

            if (_selectedStatusFilter == 'Confirmados' && !e.isAttending) return false;
            if (_selectedStatusFilter == 'Não Vão' && !e.isDeclined) return false;
            if (_selectedStatusFilter == 'Não Confirmaram' && !e.isPending) return false;
            if (_selectedStatusFilter == 'Ônibus' && (!e.isAttending || !e.rsvp!.needsTransport)) return false;
            if (_selectedStatusFilter == 'Portaria (Check-in)' && (!e.isAttending || !e.rsvp!.checkedIn)) {
              return false;
            }

            if (_selectedSectorFilter != 'Todos' && e.sector != _selectedSectorFilter) {
              return false;
            }

            if (_searchQuery.isNotEmpty) {
              final q = _normalize(_searchQuery);
              final matchName = _normalize(e.name).contains(q);
              final matchReg = e.registration.toLowerCase().contains(q);
              final matchCargo = _normalize(e.cargo).contains(q);
              final matchSector = _normalize(e.sector).contains(q);
              final matchUnit = _normalize(e.unit).contains(q);
              final matchRegional = _normalize(e.regional).contains(q);
              return matchName || matchReg || matchCargo || matchSector || matchUnit || matchRegional;
            }

            return true;
          }).toList();

          final pedraFiltered = filtered.where((e) => e.unitGroup == 'Pedra').toList();
          final vertenteFiltered = filtered.where((e) => e.unitGroup == 'Vertente').toList();

          final showPedraSection = _selectedUnitFilter == 'Todas' || _selectedUnitFilter == 'Pedra';
          final showVertenteSection = _selectedUnitFilter == 'Todas' || _selectedUnitFilter == 'Vertente';

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // CARDS DE MÉTRICAS EM DESTAQUE (Responsivo)
              LayoutBuilder(
                builder: (context, constraints) {
                  final isWide = constraints.maxWidth >= 900;
                  final cards = [
                    _buildMetricCard(
                      'Confirmados (Vão)',
                      '${confirmedEntries.length}',
                      'de ${allEntries.length} colaboradores',
                      AppColors.approved,
                      AppColors.approvedLight,
                      Icons.check_circle_outline_rounded,
                    ),
                    _buildMetricCard(
                      'Não Comparecerão',
                      '${declinedEntries.length}',
                      'Recusas registradas',
                      AppColors.rejected,
                      AppColors.rejectedLight,
                      Icons.cancel_outlined,
                    ),
                    _buildMetricCard(
                      'Não Confirmaram',
                      '${pendingEntries.length}',
                      'Aguardando resposta',
                      AppColors.pending,
                      AppColors.pendingLight,
                      Icons.hourglass_empty_rounded,
                    ),
                    _buildMetricCard(
                      'TOTAL GERAL',
                      '$totalHeadcount',
                      'Buffet ($companions acomp. • $children cr.)',
                      AppColors.primaryDark,
                      AppColors.primaryContainer.withValues(alpha: 0.65),
                      Icons.restaurant_rounded,
                    ),
                    _buildMetricCard(
                      'Ônibus / Van',
                      '$busPassTotal',
                      'Passageiros totais',
                      AppColors.primary,
                      AppColors.primaryContainer,
                      Icons.directions_bus_rounded,
                    ),
                    _buildMetricCard(
                      'Check-in Portaria',
                      '$checkedInCount / ${confirmedEntries.length}',
                      'Presentes no local',
                      AppColors.approved,
                      AppColors.approvedLight,
                      Icons.fact_check_rounded,
                    ),
                  ];

                  final crossAxisCount = isWide ? 3 : 2;
                  final rows = <Widget>[];
                  for (var i = 0; i < cards.length; i += crossAxisCount) {
                    final rowChildren = <Widget>[];
                    for (var j = 0; j < crossAxisCount; j++) {
                      if (j > 0) rowChildren.add(const SizedBox(width: 10));
                      if (i + j < cards.length) {
                        rowChildren.add(Expanded(child: cards[i + j]));
                      } else {
                        rowChildren.add(const Expanded(child: SizedBox.shrink()));
                      }
                    }
                    if (i > 0) rows.add(const SizedBox(height: 10));
                    rows.add(Row(children: rowChildren));
                  }
                  return Column(children: rows);
                },
              ),

              const SizedBox(height: 16),

              // BOTÃO RÁPIDO PARA COPIAR RELATÓRIO
              ElevatedButton.icon(
                onPressed: () => _exportSummaryToClipboard(allEntries),
                icon: const Icon(Icons.copy_rounded, size: 18),
                label: const Text('Copiar Relatório Completo para WhatsApp / RH'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),

              const SizedBox(height: 18),

              // BUSCA
              TextField(
                controller: _searchController,
                onChanged: (val) => setState(() => _searchQuery = val.trim()),
                decoration: InputDecoration(
                  hintText: 'Buscar funcionário por nome, matrícula, cargo, setor ou unidade...',
                  prefixIcon: const Icon(Icons.search_rounded, size: 20),
                  suffixIcon: _searchQuery.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.clear, size: 18),
                          onPressed: () {
                            _searchController.clear();
                            setState(() => _searchQuery = '');
                          },
                        )
                      : null,
                ),
              ),

              const SizedBox(height: 10),

              // FILTRO DE UNIDADE (Pedra / Vertente)
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _buildUnitChip('Todas', 'Todas as Unidades (${allEntries.length})'),
                    const SizedBox(width: 6),
                    _buildUnitChip('Pedra', 'Unidade Pedra ($totalPedra)'),
                    const SizedBox(width: 6),
                    _buildUnitChip('Vertente', 'Unidade Vertente ($totalVertente)'),
                  ],
                ),
              ),

              const SizedBox(height: 8),

              // CHIPS DE STATUS (Com contagem)
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    ('Todos', 'Todos (${allEntries.length})'),
                    ('Confirmados', 'Vão (${confirmedEntries.length})'),
                    ('Não Vão', 'Não Vão (${declinedEntries.length})'),
                    ('Não Confirmaram', 'Não Confirmaram (${pendingEntries.length})'),
                    ('Ônibus', 'Ônibus'),
                    ('Portaria (Check-in)', 'Portaria (Check-in)'),
                  ].map((item) {
                    final key = item.$1;
                    final label = item.$2;
                    final isSel = _selectedStatusFilter == key;
                    return Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: ChoiceChip(
                        label: Text(label),
                        selected: isSel,
                        onSelected: (selected) {
                          if (selected) setState(() => _selectedStatusFilter = key);
                        },
                        selectedColor: AppColors.primary,
                        backgroundColor: AppColors.surfaceVariant,
                        labelStyle: TextStyle(
                          fontSize: 12,
                          fontWeight: isSel ? FontWeight.bold : FontWeight.w500,
                          color: isSel ? Colors.white : AppColors.textPrimary,
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ),

              const SizedBox(height: 6),

              // CHIPS DE SETOR
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: ['Todos', ...AppConstants.departments].map((sec) {
                    final isSel = _selectedSectorFilter == sec;
                    return Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: FilterChip(
                        label: Text(sec == 'Todos' ? 'Todos os Setores' : sec),
                        selected: isSel,
                        onSelected: (selected) {
                          setState(() => _selectedSectorFilter = selected ? sec : 'Todos');
                        },
                        selectedColor: AppColors.primaryContainer,
                        backgroundColor: AppColors.surfaceVariant.withValues(alpha: 0.5),
                        labelStyle: TextStyle(
                          fontSize: 11,
                          fontWeight: isSel ? FontWeight.bold : FontWeight.normal,
                          color: isSel ? AppColors.primaryDark : AppColors.textSecondary,
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ),

              const SizedBox(height: 16),

              // CABEÇALHO GERAL DA LISTAGEM
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Lista de Funcionários — Ordem Alfabética (${filtered.length})',
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: AppColors.primaryDark),
                  ),
                ],
              ),

              const SizedBox(height: 10),

              if (filtered.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 30),
                  child: Center(
                    child: Text(
                      'Nenhum funcionário encontrado com os filtros selecionados.',
                      style: TextStyle(color: AppColors.textSecondary),
                    ),
                  ),
                )
              else ...[
                // SEÇÃO UNIDADE PEDRA
                if (showPedraSection && pedraFiltered.isNotEmpty) ...[
                  _buildUnitSection(
                    title: 'Unidade Pedra',
                    entries: pedraFiltered,
                    isExpanded: _isPedraExpanded,
                    onToggle: () => setState(() => _isPedraExpanded = !_isPedraExpanded),
                  ),
                  const SizedBox(height: 16),
                ],

                // SEÇÃO UNIDADE VERTENTE
                if (showVertenteSection && vertenteFiltered.isNotEmpty) ...[
                  _buildUnitSection(
                    title: 'Unidade Vertente',
                    entries: vertenteFiltered,
                    isExpanded: _isVertenteExpanded,
                    onToggle: () => setState(() => _isVertenteExpanded = !_isVertenteExpanded),
                  ),
                ],
              ],
            ],
          );
        },
      ),
    );
  }

  Widget _buildUnitChip(String value, String label) {
    final isSel = _selectedUnitFilter == value;
    return ChoiceChip(
      avatar: Icon(
        Icons.location_city_rounded,
        size: 16,
        color: isSel ? Colors.white : AppColors.primaryDark,
      ),
      label: Text(label),
      selected: isSel,
      onSelected: (selected) {
        if (selected) setState(() => _selectedUnitFilter = value);
      },
      selectedColor: AppColors.primaryDark,
      backgroundColor: AppColors.primaryContainer.withValues(alpha: 0.45),
      labelStyle: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.bold,
        color: isSel ? Colors.white : AppColors.primaryDark,
      ),
    );
  }

  Widget _buildUnitSection({
    required String title,
    required List<_EmployeeRsvpEntry> entries,
    required bool isExpanded,
    required VoidCallback onToggle,
  }) {
    final goingCount = entries.where((e) => e.isAttending).length;
    final declinedCount = entries.where((e) => e.isDeclined).length;
    final pendingCount = entries.where((e) => e.isPending).length;

    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Cabeçalho da Unidade (clicável para recolher/expandir)
          InkWell(
            onTap: onToggle,
            borderRadius: BorderRadius.vertical(
              top: const Radius.circular(16),
              bottom: Radius.circular(isExpanded ? 0 : 16),
            ),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              decoration: BoxDecoration(
                color: AppColors.primaryDark.withValues(alpha: 0.08),
                borderRadius: BorderRadius.vertical(
                  top: const Radius.circular(15),
                  bottom: Radius.circular(isExpanded ? 0 : 15),
                ),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: AppColors.primaryDark,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(Icons.agriculture_rounded, color: Colors.white, size: 20),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '$title (${entries.length})',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: AppColors.primaryDark,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Wrap(
                          spacing: 8,
                          runSpacing: 4,
                          children: [
                            _buildMiniStatPill('$goingCount vão', AppColors.approved, AppColors.approvedLight),
                            _buildMiniStatPill('$declinedCount não vão', AppColors.rejected, AppColors.rejectedLight),
                            _buildMiniStatPill('$pendingCount pendentes', AppColors.pending, AppColors.pendingLight),
                          ],
                        ),
                      ],
                    ),
                  ),
                  AnimatedRotation(
                    turns: isExpanded ? 0.5 : 0.0,
                    duration: const Duration(milliseconds: 200),
                    child: const Icon(Icons.keyboard_arrow_down_rounded, color: AppColors.primaryDark, size: 26),
                  ),
                ],
              ),
            ),
          ),

          if (isExpanded) ...[
            const Divider(height: 1, color: AppColors.border),
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              padding: const EdgeInsets.all(12),
              itemCount: entries.length,
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (context, index) => _buildEmployeeCard(entries[index]),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildMiniStatPill(String text, Color textColor, Color bgColor) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        text,
        style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: textColor),
      ),
    );
  }

  Widget _buildEmployeeCard(_EmployeeRsvpEntry entry) {
    final rsvp = entry.rsvp;

    final Color statusColor;
    final Color statusBg;
    final IconData statusIcon;
    final String statusLabel;

    if (entry.isAttending) {
      statusColor = AppColors.approved;
      statusBg = AppColors.approvedLight;
      statusIcon = Icons.check_circle_rounded;
      statusLabel = 'Confirmou • Vai';
    } else if (entry.isDeclined) {
      statusColor = AppColors.rejected;
      statusBg = AppColors.rejectedLight;
      statusIcon = Icons.cancel_rounded;
      statusLabel = 'Confirmou • Não vai';
    } else {
      statusColor = AppColors.pending;
      statusBg = AppColors.pendingLight;
      statusIcon = Icons.hourglass_top_rounded;
      statusLabel = 'Não confirmou';
    }

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: statusColor.withValues(alpha: entry.isPending ? 0.25 : 0.4),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              CircleAvatar(
                radius: 19,
                backgroundColor: statusBg,
                child: Icon(statusIcon, color: statusColor, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        Text(
                          entry.name,
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: statusBg,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            statusLabel,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: statusColor,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Mat: ${entry.registration} • ${entry.cargo}',
                      style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                    ),
                    Text(
                      '${entry.sector} • ${entry.unit}',
                      style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: AppColors.primaryDark),
                    ),
                  ],
                ),
              ),
              // Botão de Check-in na portaria (somente para quem confirmou presença)
              if (entry.isAttending && rsvp != null) ...[
                IconButton(
                  icon: Icon(
                    rsvp.checkedIn ? Icons.verified_rounded : Icons.radio_button_unchecked_rounded,
                    color: rsvp.checkedIn ? AppColors.approved : AppColors.textTertiary,
                    size: 26,
                  ),
                  tooltip: rsvp.checkedIn ? 'Check-in Realizado' : 'Marcar Entrada na Portaria',
                  onPressed: () => _rsvpService.toggleCheckIn(rsvp.registration, !rsvp.checkedIn),
                ),
              ],
            ],
          ),

          // Detalhes extras para quem já respondeu
          if (rsvp != null) ...[
            const SizedBox(height: 8),
            const Divider(height: 1),
            const SizedBox(height: 8),
            if (rsvp.isAttending) ...[
              Wrap(
                spacing: 14,
                runSpacing: 6,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.people_alt_outlined, size: 15, color: AppColors.textSecondary),
                      const SizedBox(width: 5),
                      Text(
                        rsvp.hasCompanion
                            ? 'Acomp.: ${rsvp.companionName ?? "Sim"}${rsvp.childrenCount > 0 ? " + ${rsvp.childrenCount} cr." : ""}'
                            : (rsvp.childrenCount > 0 ? '${rsvp.childrenCount} crianças' : 'Sem acompanhantes'),
                        style: const TextStyle(fontSize: 12, color: AppColors.textPrimary),
                      ),
                    ],
                  ),
                  if (rsvp.needsTransport)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.directions_bus_rounded, size: 15, color: AppColors.primary),
                        const SizedBox(width: 5),
                        Text(
                          'Ônibus: ${rsvp.transportLocation ?? "Sim"}',
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.primary),
                        ),
                      ],
                    ),
                  if (rsvp.dietaryRestrictions != null && rsvp.dietaryRestrictions != 'Nenhuma')
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.restaurant_menu_rounded, size: 15, color: AppColors.pending),
                        const SizedBox(width: 5),
                        Text(
                          'Alimentação: ${rsvp.dietaryRestrictions}',
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.pending),
                        ),
                      ],
                    ),
                  if (rsvp.phone != null && rsvp.phone!.isNotEmpty)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.phone_outlined, size: 15, color: AppColors.textSecondary),
                        const SizedBox(width: 5),
                        Text(
                          rsvp.phone!,
                          style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                        ),
                      ],
                    ),
                ],
              ),
            ] else ...[
              Row(
                children: [
                  const Icon(Icons.info_outline_rounded, size: 15, color: AppColors.rejected),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      rsvp.notAttendingReason?.isNotEmpty ?? false
                          ? 'Motivo: ${rsvp.notAttendingReason}'
                          : 'Não comparecerá (sem motivo informado)',
                      style: const TextStyle(fontSize: 12, color: AppColors.rejected),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ],
      ),
    );
  }

  Widget _buildMetricCard(
    String label,
    String value,
    String subtitle,
    Color color,
    Color bgColor,
    IconData icon,
  ) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: color,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Icon(icon, size: 18, color: color),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            value,
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            subtitle,
            style: const TextStyle(
              fontSize: 11,
              color: AppColors.textSecondary,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}
