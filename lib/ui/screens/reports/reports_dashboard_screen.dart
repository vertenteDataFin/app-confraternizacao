import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/utils/date_time_utils.dart';
import '../../../data/models/overtime_request_model.dart';
import '../../../data/models/user_profile_model.dart';
import '../../../data/services/overtime_service.dart';
import '../audit/time_clock_audit_screen.dart';

class ReportsDashboardScreen extends StatefulWidget {
  final UserProfileModel? currentUserProfile;

  const ReportsDashboardScreen({
    super.key,
    this.currentUserProfile,
  });

  @override
  State<ReportsDashboardScreen> createState() => _ReportsDashboardScreenState();
}

class _ReportsDashboardScreenState extends State<ReportsDashboardScreen> {
  final _overtimeService = OvertimeService();
  DateTime _currentMonth = DateTime(DateTime.now().year, DateTime.now().month);
  late String _selectedDepartment;
  bool _isDepartmentExpanded = false;

  bool get _isAdmin => widget.currentUserProfile?.isAdmin == true;
  String get _managerDepartment => widget.currentUserProfile?.department ?? '';

  @override
  void initState() {
    super.initState();
    if (!_isAdmin && _managerDepartment.isNotEmpty) {
      _selectedDepartment = _managerDepartment;
    } else {
      _selectedDepartment = 'Todos';
    }
  }

  void _previousMonth() {
    setState(() {
      _currentMonth = DateTime(_currentMonth.year, _currentMonth.month - 1);
    });
  }

  void _nextMonth() {
    setState(() {
      _currentMonth = DateTime(_currentMonth.year, _currentMonth.month + 1);
    });
  }

  void _showExportSummary(List<OvertimeRequestModel> requests, int approvedMins) {
    final monthStr = DateFormat('MM/yyyy').format(_currentMonth);
    final approvedList = requests.where((r) => r.isApproved).toList();

    // Agrupamento por colaborador
    final Map<String, int> employeeHours = {};
    for (final r in approvedList) {
      final key = '${r.employeeName} (${r.employeeRegistration.isNotEmpty ? r.employeeRegistration : r.department})';
      employeeHours[key] = (employeeHours[key] ?? 0) + r.totalMinutes;
    }

    final StringBuffer buffer = StringBuffer();
    buffer.writeln('📋 *RELATÓRIO DE HORAS EXTRAS - $monthStr*');
    buffer.writeln('Setor: $_selectedDepartment');
    buffer.writeln('Total de Horas Aprovadas: ${DateTimeUtils.formatMinutes(approvedMins)} (${DateTimeUtils.formatDecimalHours(approvedMins)})');
    buffer.writeln('-----------------------------------');
    buffer.writeln('*Detalhamento por Colaborador:*');

    employeeHours.forEach((emp, mins) {
      buffer.writeln('• $emp: ${DateTimeUtils.formatMinutes(mins)} (${DateTimeUtils.formatDecimalHours(mins)})');
    });

    buffer.writeln('-----------------------------------');
    buffer.writeln('Gerado via ${AppConstants.appName}');

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return Padding(
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 20,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Resumo para Folha / RH',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.of(ctx).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.surfaceVariant,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: SingleChildScrollView(
                  child: Text(
                    buffer.toString(),
                    style: const TextStyle(fontFamily: 'monospace', fontSize: 13),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              ElevatedButton.icon(
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: buffer.toString()));
                  Navigator.of(ctx).pop();
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Relatório copiado para a área de transferência!'),
                      backgroundColor: AppColors.approved,
                    ),
                  );
                },
                icon: const Icon(Icons.copy_rounded, size: 18),
                label: const Text('Copiar Texto para Enviar ao RH / WhatsApp'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final monthFormat = DateFormat('MMMM yyyy', 'pt_BR');

    return Scaffold(
      appBar: AppBar(
        title: Text(_isAdmin ? 'Dashboard Geral de Horas Extras' : 'Painel de Horas • $_managerDepartment'),
        actions: [
          IconButton(
            icon: const Icon(Icons.share_rounded),
            tooltip: 'Exportar Resumo',
            onPressed: () {}, // Will be hooked in StreamBuilder
          ),
        ],
      ),
      body: StreamBuilder<List<OvertimeRequestModel>>(
        stream: _overtimeService.getAllRequestsStream(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting && !snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          final allRequests = snapshot.data ?? [];

          // Filtro por Mês selecionado
          final monthRequests = allRequests.where((r) {
            final d = r.parsedDate;
            if (d == null) return false;
            return d.year == _currentMonth.year && d.month == _currentMonth.month;
          }).toList();

          // Filtro hierárquico por Departamento
          final filteredRequests = monthRequests.where((r) {
            if (!_isAdmin) {
              return _managerDepartment.isEmpty || r.department == _managerDepartment;
            }
            if (_selectedDepartment == 'Todos') return true;
            return r.department == _selectedDepartment;
          }).toList();

          // Totais em minutos
          final approvedList = filteredRequests.where((r) => r.isApproved).toList();
          final pendingList = filteredRequests.where((r) => r.isPending).toList();
          final rejectedList = filteredRequests.where((r) => r.isRejected).toList();

          final approvedMins = approvedList.fold<int>(0, (sum, r) => sum + r.totalMinutes);
          final pendingMins = pendingList.fold<int>(0, (sum, r) => sum + r.totalMinutes);
          final rejectedMins = rejectedList.fold<int>(0, (sum, r) => sum + r.totalMinutes);
          final totalMins = approvedMins + pendingMins + rejectedMins;

          // Agrupamento por Motivo
          final Map<String, int> reasonMinutes = {};
          for (final r in approvedList) {
            final key = r.reason.length > 25 ? '${r.reason.substring(0, 25)}...' : r.reason;
            reasonMinutes[key] = (reasonMinutes[key] ?? 0) + r.totalMinutes;
          }

          // Agrupamento por Colaborador (Top horas aprovadas)
          final Map<String, int> employeeMinutes = {};
          for (final r in approvedList) {
            employeeMinutes[r.employeeName] = (employeeMinutes[r.employeeName] ?? 0) + r.totalMinutes;
          }
          final topEmployees = employeeMinutes.entries.toList()
            ..sort((a, b) => b.value.compareTo(a.value));

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // Seletor de Mês
              Card(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      IconButton(
                        icon: const Icon(Icons.chevron_left_rounded),
                        onPressed: _previousMonth,
                      ),
                      Row(
                        children: [
                          const Icon(Icons.calendar_month_rounded, size: 18, color: AppColors.primary),
                          const SizedBox(width: 8),
                          Text(
                            monthFormat.format(_currentMonth).toUpperCase(),
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                              color: AppColors.primaryDark,
                            ),
                          ),
                        ],
                      ),
                      IconButton(
                        icon: const Icon(Icons.chevron_right_rounded),
                        onPressed: _nextMonth,
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 10),

              // Banner de Setor para Gestor ou Seletor para Administrador Geral
              if (!_isAdmin) ...[
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: AppColors.primaryContainer.withValues(alpha: 0.6),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.primaryLight.withValues(alpha: 0.4)),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.domain_rounded, size: 20, color: AppColors.primaryDark),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Métricas do Setor: $_managerDepartment',
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            color: AppColors.primaryDark,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ] else ...[
                _buildDepartmentCollapsibleSelector(monthRequests),
              ],

              const SizedBox(height: 14),

              // Cards de Métricas Principais
              Row(
                children: [
                  Expanded(
                    child: _buildMetricCard(
                      'Horas Aprovadas',
                      DateTimeUtils.formatDecimalHours(approvedMins),
                      '${approvedList.length} solicitações',
                      AppColors.approved,
                      AppColors.approvedLight,
                      Icons.check_circle_outline,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _buildMetricCard(
                      'Horas Pendentes',
                      DateTimeUtils.formatDecimalHours(pendingMins),
                      '${pendingList.length} solicitações',
                      AppColors.pending,
                      AppColors.pendingLight,
                      Icons.hourglass_empty_rounded,
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 10),

              Row(
                children: [
                  Expanded(
                    child: _buildMetricCard(
                      'Horas Recusadas',
                      DateTimeUtils.formatDecimalHours(rejectedMins),
                      '${rejectedList.length} solicitações',
                      AppColors.rejected,
                      AppColors.rejectedLight,
                      Icons.cancel_outlined,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _buildMetricCard(
                      'Total Solicitado',
                      DateTimeUtils.formatDecimalHours(totalMins),
                      '${filteredRequests.length} no total',
                      AppColors.primaryDark,
                      AppColors.primaryContainer,
                      Icons.trending_up_rounded,
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 16),

              // Botão de Exportação para Folha
              ElevatedButton.icon(
                onPressed: () => _showExportSummary(filteredRequests, approvedMins),
                icon: const Icon(Icons.receipt_long_rounded, size: 20),
                label: const Text('Exportar Resumo para Fechamento de Folha / RH'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
              ),

              const SizedBox(height: 10),

              // Botão de Auditoria & Cruzamento com Relógio de Ponto
              OutlinedButton.icon(
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => TimeClockAuditScreen(
                        currentUserProfile: widget.currentUserProfile,
                      ),
                    ),
                  );
                },
                icon: const Icon(Icons.rule_rounded, size: 20, color: AppColors.primaryDark),
                label: const Text(
                  'Auditoria & Cruzamento com Relógio de Ponto (.TXT)',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.primaryDark,
                  side: const BorderSide(color: AppColors.primary, width: 1.5),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
              ),

              const SizedBox(height: 20),

              // Top Colaboradores com Horas Extras
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          Icon(Icons.leaderboard_rounded, size: 20, color: AppColors.primary),
                          SizedBox(width: 8),
                          Text(
                            'Ranking de Horas Aprovadas no Mês',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                              color: AppColors.primaryDark,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      if (topEmployees.isEmpty)
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 16),
                          child: Center(
                            child: Text(
                              'Nenhuma hora aprovada neste mês.',
                              style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
                            ),
                          ),
                        )
                      else
                        ...topEmployees.take(7).map((entry) {
                          final pct = approvedMins > 0 ? entry.value / approvedMins : 0.0;
                          return Padding(
                            padding: const EdgeInsets.symmetric(vertical: 6),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Expanded(
                                      child: Text(
                                        entry.key,
                                        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    Text(
                                      '${DateTimeUtils.formatMinutes(entry.value)} (${DateTimeUtils.formatDecimalHours(entry.value)})',
                                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.primaryDark),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(4),
                                  child: LinearProgressIndicator(
                                    value: pct,
                                    minHeight: 6,
                                    backgroundColor: AppColors.surfaceVariant,
                                    color: AppColors.primary,
                                  ),
                                ),
                              ],
                            ),
                          );
                        }),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 16),

              // Distribuição por Motivo
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          Icon(Icons.pie_chart_outline_rounded, size: 20, color: AppColors.primary),
                          SizedBox(width: 8),
                          Text(
                            'Motivos de Hora Extra',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                              color: AppColors.primaryDark,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      if (reasonMinutes.isEmpty)
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 16),
                          child: Center(
                            child: Text(
                              'Sem registros aprovados.',
                              style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
                            ),
                          ),
                        )
                      else
                        ...reasonMinutes.entries.map((entry) {
                          return Padding(
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Text(entry.key, style: const TextStyle(fontSize: 13)),
                                ),
                                Text(
                                  DateTimeUtils.formatDecimalHours(entry.value),
                                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                                ),
                              ],
                            ),
                          );
                        }),
                    ],
                  ),
                ),
              ),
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
        borderRadius: BorderRadius.circular(16),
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
          const SizedBox(height: 8),
          Text(
            value,
            style: TextStyle(
              fontSize: 20,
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
          ),
        ],
      ),
    );
  }

  Widget _buildDepartmentCollapsibleSelector(List<OvertimeRequestModel> monthRequests) {
    final departmentList = ['Todos', ...AppConstants.departments];
    final selectedLabel = _selectedDepartment == 'Todos' ? 'Todos os Setores (Geral)' : _selectedDepartment;

    int getDeptCount(String dep) {
      if (dep == 'Todos') return monthRequests.length;
      return monthRequests.where((r) => r.department == dep).length;
    }

    final currentFilterCount = getDeptCount(_selectedDepartment);

    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: _isDepartmentExpanded ? AppColors.primary : AppColors.border,
          width: _isDepartmentExpanded ? 1.5 : 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header clicável que expande/recolhe a lista
          InkWell(
            onTap: () {
              setState(() {
                _isDepartmentExpanded = !_isDepartmentExpanded;
              });
            },
            borderRadius: BorderRadius.circular(14),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: _selectedDepartment != 'Todos'
                          ? AppColors.primary
                          : AppColors.primaryContainer.withValues(alpha: 0.6),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      Icons.domain_rounded,
                      size: 20,
                      color: _selectedDepartment != 'Todos'
                          ? Colors.white
                          : AppColors.primaryDark,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Text(
                              'FILTRAR POR SETOR',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                                color: AppColors.textSecondary,
                                letterSpacing: 0.5,
                              ),
                            ),
                            if (_selectedDepartment != 'Todos') ...[
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                                decoration: BoxDecoration(
                                  color: AppColors.primaryLight.withValues(alpha: 0.25),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: const Text(
                                  'Filtro Ativo',
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                    color: AppColors.primaryDark,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          selectedLabel,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: AppColors.primaryDark,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  if (_selectedDepartment != 'Todos') ...[
                    IconButton(
                      icon: const Icon(Icons.close_rounded, size: 18, color: AppColors.rejected),
                      tooltip: 'Remover filtro (ver Todos)',
                      onPressed: () {
                        setState(() {
                          _selectedDepartment = 'Todos';
                          _isDepartmentExpanded = false;
                        });
                      },
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                    ),
                    const SizedBox(width: 4),
                  ],
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceVariant,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      '$currentFilterCount ${currentFilterCount == 1 ? "solic." : "solic."}',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  AnimatedRotation(
                    turns: _isDepartmentExpanded ? 0.5 : 0.0,
                    duration: const Duration(milliseconds: 200),
                    child: const Icon(
                      Icons.keyboard_arrow_down_rounded,
                      color: AppColors.primary,
                      size: 24,
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Conteúdo Recolhível
          AnimatedCrossFade(
            crossFadeState: _isDepartmentExpanded
                ? CrossFadeState.showSecond
                : CrossFadeState.showFirst,
            duration: const Duration(milliseconds: 250),
            firstChild: const SizedBox.shrink(),
            secondChild: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Divider(height: 1, color: AppColors.border),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                  child: Column(
                    children: departmentList.map((dep) {
                      final isSelected = _selectedDepartment == dep;
                      final count = getDeptCount(dep);
                      final label = dep == 'Todos' ? 'Todos os Setores (Visão Geral)' : dep;

                      return Container(
                        margin: const EdgeInsets.symmetric(vertical: 2),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? AppColors.primaryContainer.withValues(alpha: 0.5)
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(10),
                          border: isSelected
                              ? Border.all(
                                  color: AppColors.primaryLight.withValues(alpha: 0.6),
                                  width: 1,
                                )
                              : null,
                        ),
                        child: ListTile(
                          dense: true,
                          visualDensity: VisualDensity.compact,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 0),
                          leading: Icon(
                            isSelected
                                ? Icons.check_circle_rounded
                                : Icons.radio_button_unchecked_rounded,
                            size: 18,
                            color: isSelected ? AppColors.primary : AppColors.textTertiary,
                          ),
                          title: Text(
                            label,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                              color: isSelected ? AppColors.primaryDark : AppColors.textPrimary,
                            ),
                          ),
                          trailing: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? AppColors.primary
                                  : (count > 0 ? AppColors.surfaceVariant : Colors.transparent),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              count > 0 ? '$count' : '0',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: isSelected
                                    ? Colors.white
                                    : (count > 0 ? AppColors.textSecondary : AppColors.textTertiary),
                              ),
                            ),
                          ),
                          onTap: () {
                            setState(() {
                              _selectedDepartment = dep;
                              _isDepartmentExpanded = false;
                            });
                          },
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
