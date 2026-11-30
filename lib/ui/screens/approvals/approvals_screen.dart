import 'package:flutter/material.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/utils/date_time_utils.dart';
import '../../../data/models/overtime_request_model.dart';
import '../../../data/models/user_profile_model.dart';
import '../../../data/services/auth_service.dart';
import '../../../data/services/overtime_service.dart';
import '../../widgets/overtime_card.dart';
import '../requests/request_detail_screen.dart';

class ApprovalsScreen extends StatefulWidget {
  final UserProfileModel? currentUserProfile;

  const ApprovalsScreen({
    super.key,
    this.currentUserProfile,
  });

  @override
  State<ApprovalsScreen> createState() => _ApprovalsScreenState();
}

class _ApprovalsScreenState extends State<ApprovalsScreen> {
  final _overtimeService = OvertimeService();
  final _authService = AuthService();
  final _searchController = TextEditingController();

  late String _selectedDepartment;
  String _searchQuery = '';
  bool _isProcessingBatch = false;
  bool _isDepartmentExpanded = false;

  bool get _isAdmin => widget.currentUserProfile?.isAdmin == true;
  String get _managerDepartment => widget.currentUserProfile?.department ?? '';

  @override
  void initState() {
    super.initState();
    // Se for gestor de setor, fixa o departamento no setor dele. Se for Admin/RH, permite 'Todos'
    if (!_isAdmin && _managerDepartment.isNotEmpty) {
      _selectedDepartment = _managerDepartment;
    } else {
      _selectedDepartment = 'Todos';
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _approveSingle(OvertimeRequestModel request) async {
    // Validação hierárquica: Gestor não pode aprovar horas de outro setor
    if (!_isAdmin && request.department != _managerDepartment) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Você só tem permissão para aprovar horas do setor $_managerDepartment.'),
          backgroundColor: AppColors.rejected,
        ),
      );
      return;
    }

    final approverName =
        widget.currentUserProfile?.name ?? _authService.currentUser?.displayName ?? 'Gestor';

    try {
      await _overtimeService.approveRequest(
        requestId: request.id,
        approverName: approverName,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(Icons.check_circle, color: Colors.white, size: 18),
                const SizedBox(width: 8),
                Expanded(child: Text('Solicitação de ${request.employeeName} aceita!')),
              ],
            ),
            backgroundColor: AppColors.approved,
            duration: const Duration(seconds: 2),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro ao aceitar: $e'), backgroundColor: AppColors.rejected),
        );
      }
    }
  }

  Future<void> _rejectSingle(OvertimeRequestModel request) async {
    // Validação hierárquica: Gestor não pode recusar horas de outro setor
    if (!_isAdmin && request.department != _managerDepartment) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Você só tem permissão para gerenciar horas do setor $_managerDepartment.'),
          backgroundColor: AppColors.rejected,
        ),
      );
      return;
    }

    final reasonController = TextEditingController();
    final formKey = GlobalKey<FormState>();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text('Recusar: ${request.employeeName}'),
          content: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Informe o motivo da recusa (obrigatório):',
                  style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: reasonController,
                  maxLines: 3,
                  autofocus: true,
                  validator: (v) =>
                      v == null || v.trim().isEmpty ? 'A justificativa é obrigatória' : null,
                  decoration: const InputDecoration(
                    hintText: 'Ex: Limite de horas do setor atingido / Necessidade cancelada',
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Voltar'),
            ),
            ElevatedButton(
              onPressed: () {
                if (formKey.currentState!.validate()) {
                  Navigator.of(ctx).pop(true);
                }
              },
              style: ElevatedButton.styleFrom(backgroundColor: AppColors.rejected),
              child: const Text('Confirmar Recusa'),
            ),
          ],
        );
      },
    );

    if (confirmed == true && mounted) {
      final approverName =
          widget.currentUserProfile?.name ?? _authService.currentUser?.displayName ?? 'Gestor';

      try {
        await _overtimeService.rejectRequest(
          requestId: request.id,
          approverName: approverName,
          reason: reasonController.text.trim(),
        );
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Row(
                children: [
                  const Icon(Icons.cancel, color: Colors.white, size: 18),
                  const SizedBox(width: 8),
                  Expanded(child: Text('Solicitação de ${request.employeeName} recusada.')),
                ],
              ),
              backgroundColor: AppColors.rejected,
              duration: const Duration(seconds: 2),
            ),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Erro ao recusar: $e'), backgroundColor: AppColors.rejected),
          );
        }
      }
    }
  }

  Future<void> _approveAll(List<OvertimeRequestModel> requests) async {
    if (requests.isEmpty) return;

    // Filtra para garantir que o gestor só aprove do seu próprio setor
    final validRequests = _isAdmin
        ? requests
        : requests.where((r) => r.department == _managerDepartment).toList();

    if (validRequests.isEmpty) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Aceitar Todas as Solicitações?'),
        content: Text(
          _isAdmin
              ? 'Deseja aceitar todas as ${validRequests.length} solicitações em aberto exibidas?'
              : 'Deseja aceitar todas as ${validRequests.length} solicitações em aberto do setor $_managerDepartment?',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Cancelar')),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.approved),
            child: Text('Aceitar Todas (${validRequests.length})'),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      setState(() => _isProcessingBatch = true);
      final approverName =
          widget.currentUserProfile?.name ?? _authService.currentUser?.displayName ?? 'Gestor';

      int successCount = 0;
      for (final req in validRequests) {
        try {
          await _overtimeService.approveRequest(
            requestId: req.id,
            approverName: approverName,
          );
          successCount++;
        } catch (_) {}
      }

      if (mounted) {
        setState(() => _isProcessingBatch = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('$successCount solicitações aceitas com sucesso!'),
            backgroundColor: AppColors.approved,
          ),
        );
      }
    }
  }

  List<OvertimeRequestModel> _filterList(List<OvertimeRequestModel> list, String status) {
    return list.where((r) {
      if (r.status != status) return false;

      // Restrição hierárquica estrita para Gestor de Setor
      if (!_isAdmin) {
        if (_managerDepartment.isNotEmpty && r.department != _managerDepartment) {
          return false;
        }
      } else {
        // Administrador/RH pode filtrar por setor ou ver 'Todos'
        if (_selectedDepartment != 'Todos' && r.department != _selectedDepartment) {
          return false;
        }
      }

      if (_searchQuery.isNotEmpty) {
        final q = _searchQuery.toLowerCase();
        final matchName = r.employeeName.toLowerCase().contains(q);
        final matchReg = r.employeeRegistration.toLowerCase().contains(q);
        final matchReason = r.reason.toLowerCase().contains(q);
        final matchDate = r.formattedDate.contains(q);
        return matchName || matchReg || matchReason || matchDate;
      }
      return true;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<OvertimeRequestModel>>(
      stream: _overtimeService.getAllRequestsStream(),
      builder: (context, snapshot) {
        final allRequests = snapshot.data ?? [];
        final pendingList = _filterList(allRequests, AppConstants.statusPending);
        final approvedList = _filterList(allRequests, AppConstants.statusApproved);
        final rejectedList = _filterList(allRequests, AppConstants.statusRejected);

        final totalPendingMins = pendingList.fold<int>(0, (sum, r) => sum + r.totalMinutes);
        final totalApprovedMins = approvedList.fold<int>(0, (sum, r) => sum + r.totalMinutes);
        final totalRejectedMins = rejectedList.fold<int>(0, (sum, r) => sum + r.totalMinutes);

        return DefaultTabController(
          length: 3,
          child: Scaffold(
            appBar: AppBar(
              title: Text(_isAdmin ? 'Gestão Geral de Horas Extras' : 'Aprovações • $_managerDepartment'),
              bottom: TabBar(
                indicatorColor: Colors.white,
                indicatorWeight: 3,
                labelColor: Colors.white,
                unselectedLabelColor: const Color(0xFFC0C4B7),
                labelStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                unselectedLabelStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.normal),
                tabs: [
                  Tab(
                    icon: Badge(
                      isLabelVisible: pendingList.isNotEmpty,
                      label: Text('${pendingList.length}', style: const TextStyle(fontSize: 10, color: Colors.white)),
                      backgroundColor: AppColors.pending,
                      child: const Icon(Icons.pending_actions_rounded),
                    ),
                    text: 'Em Aberto (${pendingList.length})',
                  ),
                  Tab(
                    icon: const Icon(Icons.check_circle_rounded),
                    text: 'Aprovadas (${approvedList.length})',
                  ),
                  Tab(
                    icon: const Icon(Icons.cancel_rounded),
                    text: 'Recusadas (${rejectedList.length})',
                  ),
                ],
              ),
            ),
            body: Column(
              children: [
                // Top: Sector hierarchy card & search
                Container(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                  color: AppColors.surface,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Banner de setor para Gestor ou Seletor para Administrador
                      if (!_isAdmin) ...[
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          decoration: BoxDecoration(
                            color: AppColors.primaryContainer.withValues(alpha: 0.6),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: AppColors.primaryLight.withValues(alpha: 0.4)),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.security_rounded, size: 18, color: AppColors.primaryDark),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'Setor sob sua alçada: $_managerDepartment',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                    color: AppColors.primaryDark,
                                  ),
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: AppColors.primary,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: const Text(
                                  'Gestor',
                                  style: TextStyle(fontSize: 10, color: Colors.white, fontWeight: FontWeight.bold),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 8),
                      ] else ...[
                        _buildDepartmentCollapsibleSelector(allRequests),
                        const SizedBox(height: 8),
                      ],

                      // Search Input
                      TextField(
                        controller: _searchController,
                        onChanged: (val) => setState(() => _searchQuery = val.trim()),
                        decoration: InputDecoration(
                          hintText: _isAdmin
                              ? 'Buscar por colaborador, matrícula ou motivo...'
                              : 'Buscar colaboradores do setor $_managerDepartment...',
                          prefixIcon: const Icon(Icons.search, size: 20),
                          suffixIcon: _searchQuery.isNotEmpty
                              ? IconButton(
                                  icon: const Icon(Icons.clear, size: 18),
                                  onPressed: () {
                                    _searchController.clear();
                                    setState(() => _searchQuery = '');
                                  },
                                )
                              : null,
                          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        ),
                      ),
                    ],
                  ),
                ),

                const Divider(height: 1),

                // Tab Views
                Expanded(
                  child: snapshot.connectionState == ConnectionState.waiting && !snapshot.hasData
                      ? const Center(child: CircularProgressIndicator())
                      : TabBarView(
                          children: [
                            // Tab 1: Em Aberto
                            _buildPendingTab(pendingList, totalPendingMins),

                            // Tab 2: Aprovadas
                            _buildApprovedTab(approvedList, totalApprovedMins),

                            // Tab 3: Recusadas
                            _buildRejectedTab(rejectedList, totalRejectedMins),
                          ],
                        ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildPendingTab(List<OvertimeRequestModel> list, int totalMinutes) {
    if (list.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: const BoxDecoration(
                color: AppColors.approvedLight,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.done_all_rounded,
                size: 54,
                color: AppColors.approved,
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'Tudo em dia!',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              _isAdmin
                  ? 'Nenhuma solicitação em aberto aguardando aprovação.'
                  : 'Nenhuma solicitação em aberto no setor $_managerDepartment.',
              style: const TextStyle(
                fontSize: 14,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
      );
    }

    return Column(
      children: [
        // Summary row
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          color: AppColors.pendingLight.withValues(alpha: 0.5),
          child: Row(
            children: [
              const Icon(Icons.hourglass_top_rounded, size: 16, color: AppColors.pending),
              const SizedBox(width: 6),
              Text(
                '${list.length} ${list.length == 1 ? "solicitação" : "solicitações"} (${DateTimeUtils.formatDecimalHours(totalMinutes)})',
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  color: AppColors.primaryDark,
                ),
              ),
              const Spacer(),
              TextButton.icon(
                onPressed: _isProcessingBatch ? null : () => _approveAll(list),
                icon: const Icon(Icons.playlist_add_check_rounded, size: 18),
                label: const Text('Aceitar Todas', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.approved,
                  visualDensity: VisualDensity.compact,
                ),
              ),
            ],
          ),
        ),

        // List
        Expanded(
          child: ListView.builder(
            itemCount: list.length,
            padding: const EdgeInsets.symmetric(vertical: 8),
            itemBuilder: (context, index) {
              final req = list[index];
              return OvertimeCard(
                request: req,
                showManagerActions: true,
                onApprove: () => _approveSingle(req),
                onReject: () => _rejectSingle(req),
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => RequestDetailScreen(
                        request: req,
                        currentUserProfile: widget.currentUserProfile,
                      ),
                    ),
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildApprovedTab(List<OvertimeRequestModel> list, int totalMinutes) {
    if (list.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.check_circle_outline_rounded, size: 54, color: AppColors.textTertiary),
            const SizedBox(height: 12),
            Text(
              _isAdmin
                  ? 'Nenhuma hora extra aprovada encontrada.'
                  : 'Nenhuma hora extra aprovada no setor $_managerDepartment.',
              style: const TextStyle(fontSize: 14, color: AppColors.textSecondary),
            ),
          ],
        ),
      );
    }

    return Column(
      children: [
        // Summary header
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          color: AppColors.approvedLight.withValues(alpha: 0.5),
          child: Row(
            children: [
              const Icon(Icons.check_circle, size: 16, color: AppColors.approved),
              const SizedBox(width: 6),
              Text(
                'Total Aprovado: ${DateTimeUtils.formatMinutes(totalMinutes)} (${DateTimeUtils.formatDecimalHours(totalMinutes)}) • ${list.length} ${list.length == 1 ? "registro" : "registros"}',
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  color: AppColors.approved,
                ),
              ),
            ],
          ),
        ),

        // List
        Expanded(
          child: ListView.builder(
            itemCount: list.length,
            padding: const EdgeInsets.symmetric(vertical: 8),
            itemBuilder: (context, index) {
              final req = list[index];
              return OvertimeCard(
                request: req,
                showManagerActions: false,
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => RequestDetailScreen(
                        request: req,
                        currentUserProfile: widget.currentUserProfile,
                      ),
                    ),
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildRejectedTab(List<OvertimeRequestModel> list, int totalMinutes) {
    if (list.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.cancel_outlined, size: 54, color: AppColors.textTertiary),
            const SizedBox(height: 12),
            Text(
              _isAdmin
                  ? 'Nenhuma hora extra recusada no filtro atual.'
                  : 'Nenhuma hora extra recusada no setor $_managerDepartment.',
              style: const TextStyle(fontSize: 14, color: AppColors.textSecondary),
            ),
          ],
        ),
      );
    }

    return Column(
      children: [
        // Summary header
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          color: AppColors.rejectedLight.withValues(alpha: 0.5),
          child: Row(
            children: [
              const Icon(Icons.cancel, size: 16, color: AppColors.rejected),
              const SizedBox(width: 6),
              Text(
                'Total Recusado: ${DateTimeUtils.formatDecimalHours(totalMinutes)} • ${list.length} ${list.length == 1 ? "registro" : "registros"}',
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  color: AppColors.rejected,
                ),
              ),
            ],
          ),
        ),

        // List
        Expanded(
          child: ListView.builder(
            itemCount: list.length,
            padding: const EdgeInsets.symmetric(vertical: 8),
            itemBuilder: (context, index) {
              final req = list[index];
              return OvertimeCard(
                request: req,
                showManagerActions: false,
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => RequestDetailScreen(
                        request: req,
                        currentUserProfile: widget.currentUserProfile,
                      ),
                    ),
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildDepartmentCollapsibleSelector(List<OvertimeRequestModel> allRequests) {
    final departmentList = ['Todos', ...AppConstants.departments];
    final selectedLabel = _selectedDepartment == 'Todos' ? 'Todos os Setores (Geral)' : _selectedDepartment;

    int getDeptCount(String dep) {
      if (dep == 'Todos') return allRequests.length;
      return allRequests.where((r) => r.department == dep).length;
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
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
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
                      size: 18,
                      color: _selectedDepartment != 'Todos'
                          ? Colors.white
                          : AppColors.primaryDark,
                    ),
                  ),
                  const SizedBox(width: 10),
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
                            fontSize: 13,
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
                      size: 22,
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
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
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
