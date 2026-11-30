import 'package:flutter/material.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/utils/date_time_utils.dart';
import '../../../data/models/overtime_request_model.dart';
import '../../../data/models/user_profile_model.dart';
import '../../../data/services/auth_service.dart';
import '../../../data/services/overtime_service.dart';
import '../../widgets/status_badge.dart';
import '../../widgets/sync_status_indicator.dart';

class RequestDetailScreen extends StatefulWidget {
  final OvertimeRequestModel request;
  final UserProfileModel? currentUserProfile;

  const RequestDetailScreen({
    super.key,
    required this.request,
    this.currentUserProfile,
  });

  @override
  State<RequestDetailScreen> createState() => _RequestDetailScreenState();
}

class _RequestDetailScreenState extends State<RequestDetailScreen> {
  final _overtimeService = OvertimeService();
  final _authService = AuthService();
  late OvertimeRequestModel _request;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _request = widget.request;
  }

  bool get _isAdmin =>
      widget.currentUserProfile?.isAdmin == true;

  bool get _isManager =>
      widget.currentUserProfile?.isManager == true;

  bool get _canApprove {
    if (_isAdmin) return true;
    if (_isManager) {
      return widget.currentUserProfile?.department == _request.department;
    }
    return false;
  }

  bool get _isRequester =>
      _authService.currentUser?.uid == _request.requesterId;

  Future<void> _approve() async {
    final approverName =
        widget.currentUserProfile?.name ?? _authService.currentUser?.displayName ?? 'Gestor';

    setState(() => _isLoading = true);
    try {
      await _overtimeService.approveRequest(
        requestId: _request.id,
        approverName: approverName,
      );
      setState(() {
        _request = _request.copyWith(
          status: AppConstants.statusApproved,
          decidedAt: DateTime.now(),
          decidedByName: approverName,
        );
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Solicitação aprovada com sucesso!'),
            backgroundColor: AppColors.approved,
          ),
        );
        Navigator.of(context).pop();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro ao aprovar: $e'), backgroundColor: AppColors.rejected),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _reject() async {
    final reasonController = TextEditingController();
    final formKey = GlobalKey<FormState>();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          title: const Text('Reprovar Solicitação', style: TextStyle(fontWeight: FontWeight.bold)),
          content: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Informe a justificativa da recusa:',
                  style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: reasonController,
                  maxLines: 3,
                  validator: (v) =>
                      v == null || v.trim().isEmpty ? 'A justificativa é obrigatória' : null,
                  decoration: const InputDecoration(
                    hintText: 'Ex: Limite de horas excedido no setor, reposição desnecessária...',
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancelar'),
            ),
            ElevatedButton(
              onPressed: () {
                if (formKey.currentState!.validate()) {
                  Navigator.of(ctx).pop(true);
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.rejected,
              ),
              child: const Text('Confirmar Recusa'),
            ),
          ],
        );
      },
    );

    if (confirmed == true && mounted) {
      final approverName =
          widget.currentUserProfile?.name ?? _authService.currentUser?.displayName ?? 'Gestor';

      setState(() => _isLoading = true);
      try {
        await _overtimeService.rejectRequest(
          requestId: _request.id,
          approverName: approverName,
          reason: reasonController.text.trim(),
        );
        setState(() {
          _request = _request.copyWith(
            status: AppConstants.statusRejected,
            decidedAt: DateTime.now(),
            decidedByName: approverName,
            rejectionReason: reasonController.text.trim(),
          );
        });
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Solicitação reprovada.'),
              backgroundColor: AppColors.rejected,
            ),
          );
          Navigator.of(context).pop();
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Erro ao reprovar: $e'), backgroundColor: AppColors.rejected),
          );
        }
      } finally {
        if (mounted) setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _cancel() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Cancelar Solicitação?'),
        content: const Text('Tem certeza de que deseja cancelar esta solicitação de hora extra?'),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Não')),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.rejected),
            child: const Text('Sim, Cancelar'),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      setState(() => _isLoading = true);
      try {
        await _overtimeService.cancelRequest(_request.id);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Solicitação cancelada.')),
          );
          Navigator.of(context).pop();
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Erro ao cancelar: $e'), backgroundColor: AppColors.rejected),
          );
        }
      } finally {
        if (mounted) setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Detalhes da Hora Extra'),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Top Status Card
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        children: [
                          StatusBadge(status: _request.status),
                          const Spacer(),
                          SyncStatusIndicator(isOfflinePending: _request.isOfflinePending),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Colaborador Info
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Colaborador',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                              color: AppColors.primaryDark,
                            ),
                          ),
                          const SizedBox(height: 12),
                          _buildDetailRow(Icons.person_rounded, 'Nome', _request.employeeName),
                          const SizedBox(height: 8),
                          _buildDetailRow(
                            Icons.badge_rounded,
                            'Matrícula',
                            _request.employeeRegistration.isNotEmpty ? _request.employeeRegistration : 'Não informada',
                          ),
                          const SizedBox(height: 8),
                          _buildDetailRow(Icons.business_rounded, 'Setor', _request.department),
                          if (_request.requesterName != _request.employeeName) ...[
                            const SizedBox(height: 8),
                            _buildDetailRow(
                              Icons.person_add_rounded,
                              'Solicitado por',
                              _request.requesterName,
                            ),
                          ],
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
                            'Data e Horários',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                              color: AppColors.primaryDark,
                            ),
                          ),
                          const SizedBox(height: 12),
                          _buildDetailRow(Icons.calendar_today_rounded, 'Data', _request.formattedDate),
                          const SizedBox(height: 8),
                          _buildDetailRow(
                            Icons.access_time_rounded,
                            'Horário',
                            '${_request.startTime} até ${_request.endTime}',
                          ),
                          const SizedBox(height: 8),
                          _buildDetailRow(
                            Icons.timer_rounded,
                            'Duração Total',
                            '${_request.formattedDuration} (${DateTimeUtils.formatDecimalHours(_request.totalMinutes)})',
                          ),
                          const SizedBox(height: 8),
                          _buildDetailRow(Icons.category_rounded, 'Tipo de HE', _request.overtimeType),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Justificativa & Observações
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Motivo e Observações',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                              color: AppColors.primaryDark,
                            ),
                          ),
                          const SizedBox(height: 12),
                          _buildDetailRow(Icons.info_outline_rounded, 'Motivo', _request.reason),
                          if (_request.notes != null && _request.notes!.isNotEmpty) ...[
                            const SizedBox(height: 8),
                            _buildDetailRow(Icons.notes_rounded, 'Observações', _request.notes!),
                          ],
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Histórico de Decisão / Auditoria
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Auditoria & Aprovação',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                              color: AppColors.primaryDark,
                            ),
                          ),
                          const SizedBox(height: 12),
                          _buildDetailRow(
                            Icons.history_rounded,
                            'Criado em',
                            DateTimeUtils.formatDateTime(_request.createdAt),
                          ),
                          if (_request.managerName != null && _request.managerName!.isNotEmpty) ...[
                            const SizedBox(height: 8),
                            _buildDetailRow(
                              Icons.supervisor_account_rounded,
                              'Gestor Designado',
                              _request.managerName!,
                            ),
                          ],
                          if (_request.decidedAt != null) ...[
                            const SizedBox(height: 8),
                            _buildDetailRow(
                              _request.isApproved ? Icons.check_circle_outline : Icons.cancel_outlined,
                              _request.isApproved ? 'Aprovado por' : 'Reprovado por',
                              '${_request.decidedByName ?? "Gestor"} em ${DateTimeUtils.formatDateTime(_request.decidedAt!)}',
                            ),
                          ],
                          if (_request.isRejected && _request.rejectionReason != null) ...[
                            const SizedBox(height: 10),
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: AppColors.rejectedLight,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Motivo da Recusa:',
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      color: AppColors.rejected,
                                      fontSize: 12,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    _request.rejectionReason!,
                                    style: const TextStyle(
                                      color: AppColors.rejected,
                                      fontSize: 13,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 20),

                  // Actions: Manager Approve / Reject
                  if (_canApprove && _request.isPending) ...[
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _reject,
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppColors.rejected,
                              side: const BorderSide(color: AppColors.rejected, width: 1.5),
                              padding: const EdgeInsets.symmetric(vertical: 14),
                            ),
                            icon: const Icon(Icons.close_rounded),
                            label: const Text('Reprovar', style: TextStyle(fontWeight: FontWeight.bold)),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: ElevatedButton.icon(
                            onPressed: _approve,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.approved,
                              padding: const EdgeInsets.symmetric(vertical: 14),
                            ),
                            icon: const Icon(Icons.check_rounded),
                            label: const Text('Aprovar', style: TextStyle(fontWeight: FontWeight.bold)),
                          ),
                        ),
                      ],
                    ),
                  ] else if (widget.currentUserProfile?.isManager == true && !_canApprove && _request.isPending) ...[
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceVariant,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.info_outline, size: 18, color: AppColors.textSecondary),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Esta solicitação pertence ao setor ${_request.department} e cabe exclusivamente ao respectivo gestor a aprovação.',
                              style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],

                  // Actions: Requester Cancel
                  if (_isRequester && _request.isPending && !_isManager) ...[
                    OutlinedButton.icon(
                      onPressed: _cancel,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.rejected,
                        side: const BorderSide(color: AppColors.rejected),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                      icon: const Icon(Icons.cancel_outlined),
                      label: const Text('Cancelar Minha Solicitação'),
                    ),
                  ],

                  const SizedBox(height: 24),
                ],
              ),
            ),
    );
  }

  Widget _buildDetailRow(IconData icon, String label, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: AppColors.primaryLight),
        const SizedBox(width: 10),
        SizedBox(
          width: 110,
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 13,
              color: AppColors.textSecondary,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
        ),
      ],
    );
  }
}
