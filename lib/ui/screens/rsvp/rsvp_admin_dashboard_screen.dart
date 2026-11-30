import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_constants.dart';
import '../../../data/models/event_rsvp_model.dart';
import '../../../data/services/event_rsvp_service.dart';

class RsvpAdminDashboardScreen extends StatefulWidget {
  const RsvpAdminDashboardScreen({super.key});

  @override
  State<RsvpAdminDashboardScreen> createState() => _RsvpAdminDashboardScreenState();
}

class _RsvpAdminDashboardScreenState extends State<RsvpAdminDashboardScreen> {
  final _rsvpService = EventRsvpService();
  final _searchController = TextEditingController();

  String _searchQuery = '';
  String _selectedStatusFilter = 'Todos'; // Todos, Confirmados, Recusados, Ônibus
  String _selectedSectorFilter = 'Todos';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _exportSummaryToClipboard(List<EventRsvpModel> rsvps) {
    final confirmed = rsvps.where((r) => r.isAttending).toList();
    final rejected = rsvps.where((r) => !r.isAttending).toList();
    final companions = confirmed.where((r) => r.hasCompanion).length;
    final children = confirmed.fold<int>(0, (sum, r) => sum + r.childrenCount);
    final totalPeople = confirmed.length + companions + children;
    final busUsers = confirmed.where((r) => r.needsTransport).length;

    // Transporte por ponto
    final Map<String, int> busByPoint = {};
    for (final r in confirmed.where((r) => r.needsTransport)) {
      final point = r.transportLocation ?? 'Não especificado';
      final passengers = 1 + (r.hasCompanion ? 1 : 0) + r.childrenCount;
      busByPoint[point] = (busByPoint[point] ?? 0) + passengers;
    }

    final buffer = StringBuffer();
    buffer.writeln('====================================');
    buffer.writeln('📊 RESUMO DA CONFRATERNIZAÇÃO 2026');
    buffer.writeln('====================================');
    buffer.writeln('Data do Relatório: ${DateFormat("dd/MM/yyyy HH:mm").format(DateTime.now())}');
    buffer.writeln('');
    buffer.writeln('👥 PRESENÇAS:');
    buffer.writeln('• Colaboradores Confirmados: ${confirmed.length}');
    buffer.writeln('• Acompanhantes (Adultos): $companions');
    buffer.writeln('• Crianças / Dependentes: $children');
    buffer.writeln('➡️ TOTAL ESTIMADO NO EVENTO: $totalPeople pessoas');
    buffer.writeln('• Recusas / Não comparecerão: ${rejected.length}');
    buffer.writeln('');
    buffer.writeln('🚌 LOGÍSTICA DE TRANSPORTE:');
    buffer.writeln('• Total de Passageiros de Ônibus: $busUsers colaboradores (${busByPoint.values.fold<int>(0, (s, c) => s + c)} pessoas com acompanhantes)');
    busByPoint.forEach((point, count) {
      buffer.writeln('  - $point: $count pessoas');
    });
    buffer.writeln('');
    buffer.writeln('🥗 ALIMENTAÇÃO ESPECIAL:');
    final dietary = confirmed.where((r) => r.dietaryRestrictions != null && r.dietaryRestrictions != 'Nenhuma');
    if (dietary.isEmpty) {
      buffer.writeln('• Nenhuma restrição alimentar informada');
    } else {
      for (final r in dietary) {
        buffer.writeln('• ${r.name} (${r.sector}): ${r.dietaryRestrictions}');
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
              _exportSummaryToClipboard(firstList);
            },
          ),
        ],
      ),
      body: StreamBuilder<List<EventRsvpModel>>(
        stream: _rsvpService.getAllRsvpsStream(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          final allRsvps = snapshot.data ?? [];
          final confirmed = allRsvps.where((r) => r.isAttending).toList();
          final rejected = allRsvps.where((r) => !r.isAttending).toList();
          final companions = confirmed.where((r) => r.hasCompanion).length;
          final children = confirmed.fold<int>(0, (sum, r) => sum + r.childrenCount);
          final totalHeadcount = confirmed.length + companions + children;
          final busPassTotal = confirmed.where((r) => r.needsTransport).fold<int>(
                0,
                (sum, r) => sum + 1 + (r.hasCompanion ? 1 : 0) + r.childrenCount,
              );
          final checkedInCount = confirmed.where((r) => r.checkedIn).length;

          // Filtros
          final filtered = allRsvps.where((r) {
            if (_selectedStatusFilter == 'Confirmados' && !r.isAttending) return false;
            if (_selectedStatusFilter == 'Recusados' && r.isAttending) return false;
            if (_selectedStatusFilter == 'Ônibus' && (!r.isAttending || !r.needsTransport)) return false;
            if (_selectedStatusFilter == 'Portaria (Check-in)' && (!r.isAttending || !r.checkedIn)) return false;

            if (_selectedSectorFilter != 'Todos' && r.sector != _selectedSectorFilter) {
              return false;
            }

            if (_searchQuery.isNotEmpty) {
              final q = _searchQuery.toLowerCase();
              final matchName = r.name.toLowerCase().contains(q);
              final matchReg = r.registration.toLowerCase().contains(q);
              final matchSector = r.sector.toLowerCase().contains(q);
              final matchUnit = r.unit.toLowerCase().contains(q);
              return matchName || matchReg || matchSector || matchUnit;
            }

            return true;
          }).toList();

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // CARDS DE MÉTRICAS EM DESTAQUE
              Row(
                children: [
                  Expanded(
                    child: _buildMetricCard(
                      'Confirmados',
                      '${confirmed.length}',
                      'Colaboradores',
                      AppColors.approved,
                      AppColors.approvedLight,
                      Icons.person_add_alt_1_rounded,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _buildMetricCard(
                      'Acompanhantes',
                      '${companions + children}',
                      '$companions adultos • $children crianças',
                      AppColors.primary,
                      AppColors.primaryContainer,
                      Icons.people_alt_rounded,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: _buildMetricCard(
                      'TOTAL GERAL',
                      '$totalHeadcount',
                      'Pessoas para o Buffet',
                      AppColors.primaryDark,
                      AppColors.primaryContainer.withValues(alpha: 0.6),
                      Icons.restaurant_rounded,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _buildMetricCard(
                      'Ônibus / Van',
                      '$busPassTotal',
                      'Passageiros Totais',
                      AppColors.pending,
                      AppColors.pendingLight,
                      Icons.directions_bus_rounded,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: _buildMetricCard(
                      'Não Comparecerão',
                      '${rejected.length}',
                      'Recusas justificadas',
                      AppColors.rejected,
                      AppColors.rejectedLight,
                      Icons.cancel_outlined,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _buildMetricCard(
                      'Check-in Portaria',
                      '$checkedInCount / ${confirmed.length}',
                      'Presentes no Local',
                      AppColors.approved,
                      AppColors.approvedLight,
                      Icons.fact_check_rounded,
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 20),

              // BOTÃO RÁPIDO PARA COPIAR RELATÓRIO
              ElevatedButton.icon(
                onPressed: () => _exportSummaryToClipboard(allRsvps),
                icon: const Icon(Icons.copy_rounded, size: 18),
                label: const Text('Copiar Relatório Completo para WhatsApp / RH'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),

              const SizedBox(height: 20),

              // BUSCA E FILTROS DA LISTA
              TextField(
                controller: _searchController,
                onChanged: (val) => setState(() => _searchQuery = val.trim()),
                decoration: InputDecoration(
                  hintText: 'Buscar por nome, matrícula, setor ou fazenda...',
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

              // CHIPS DE STATUS
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: ['Todos', 'Confirmados', 'Recusados', 'Ônibus', 'Portaria (Check-in)'].map((status) {
                    final isSel = _selectedStatusFilter == status;
                    return Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: ChoiceChip(
                        label: Text(status),
                        selected: isSel,
                        onSelected: (selected) {
                          if (selected) setState(() => _selectedStatusFilter = status);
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

              const SizedBox(height: 14),

              // CABEÇALHO DA LISTAGEM
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Respostas Encontradas (${filtered.length})',
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: AppColors.primaryDark),
                  ),
                ],
              ),

              const SizedBox(height: 8),

              if (filtered.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 30),
                  child: Center(
                    child: Text('Nenhuma resposta encontrada com os filtros selecionados.', style: TextStyle(color: AppColors.textSecondary)),
                  ),
                )
              else
                ...filtered.map((rsvp) {
                  return Card(
                    margin: const EdgeInsets.only(bottom: 10),
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                      side: BorderSide(
                        color: rsvp.isAttending
                            ? AppColors.approved.withValues(alpha: 0.3)
                            : AppColors.rejected.withValues(alpha: 0.3),
                      ),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              CircleAvatar(
                                radius: 20,
                                backgroundColor: rsvp.isAttending ? AppColors.approvedLight : AppColors.rejectedLight,
                                child: Icon(
                                  rsvp.isAttending ? Icons.check_circle_rounded : Icons.cancel_rounded,
                                  color: rsvp.isAttending ? AppColors.approved : AppColors.rejected,
                                  size: 22,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      rsvp.name,
                                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                                    ),
                                    Text(
                                      'Mat: ${rsvp.registration} • ${rsvp.cargo}',
                                      style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                                    ),
                                    Text(
                                      '${rsvp.sector} (${rsvp.unit})',
                                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.primaryDark),
                                    ),
                                  ],
                                ),
                              ),
                              // Botão de Check-in na portaria
                              if (rsvp.isAttending) ...[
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
                          const SizedBox(height: 10),
                          const Divider(height: 1),
                          const SizedBox(height: 10),
                          if (rsvp.isAttending) ...[
                            Row(
                              children: [
                                const Icon(Icons.people_alt_outlined, size: 16, color: AppColors.textSecondary),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    rsvp.hasCompanion
                                        ? 'Acompanhante: ${rsvp.companionName ?? "Sim"}${rsvp.childrenCount > 0 ? " + ${rsvp.childrenCount} crianças" : ""}'
                                        : (rsvp.childrenCount > 0 ? '${rsvp.childrenCount} crianças' : 'Sem acompanhantes'),
                                    style: const TextStyle(fontSize: 12, color: AppColors.textPrimary),
                                  ),
                                ),
                              ],
                            ),
                            if (rsvp.needsTransport) ...[
                              const SizedBox(height: 4),
                              Row(
                                children: [
                                  const Icon(Icons.directions_bus_rounded, size: 16, color: AppColors.primary),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: Text(
                                      'Ponto de Ônibus: ${rsvp.transportLocation ?? "Sim"}',
                                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.primary),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                            if (rsvp.dietaryRestrictions != null && rsvp.dietaryRestrictions != 'Nenhuma') ...[
                              const SizedBox(height: 4),
                              Row(
                                children: [
                                  const Icon(Icons.restaurant_menu_rounded, size: 16, color: AppColors.pending),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: Text(
                                      'Alimentação: ${rsvp.dietaryRestrictions}',
                                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.pending),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                            if (rsvp.phone != null && rsvp.phone!.isNotEmpty) ...[
                              const SizedBox(height: 4),
                              Row(
                                children: [
                                  const Icon(Icons.phone_outlined, size: 16, color: AppColors.textSecondary),
                                  const SizedBox(width: 6),
                                  Text(
                                    'Tel: ${rsvp.phone}',
                                    style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                                  ),
                                ],
                              ),
                            ],
                          ] else ...[
                            Row(
                              children: [
                                const Icon(Icons.info_outline_rounded, size: 16, color: AppColors.rejected),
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
                      ),
                    ),
                  );
                }),
            ],
          );
        },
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
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: color,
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
