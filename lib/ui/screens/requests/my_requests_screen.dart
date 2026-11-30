import 'package:flutter/material.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/utils/date_time_utils.dart';
import '../../../data/models/overtime_request_model.dart';
import '../../../data/models/user_profile_model.dart';
import '../../../data/services/auth_service.dart';
import '../../../data/services/overtime_service.dart';
import '../../widgets/overtime_card.dart';
import 'new_overtime_request_screen.dart';
import 'request_detail_screen.dart';

class MyRequestsScreen extends StatefulWidget {
  final UserProfileModel? currentUserProfile;

  const MyRequestsScreen({
    super.key,
    this.currentUserProfile,
  });

  @override
  State<MyRequestsScreen> createState() => _MyRequestsScreenState();
}

class _MyRequestsScreenState extends State<MyRequestsScreen> {
  final _overtimeService = OvertimeService();
  final _authService = AuthService();

  String _filterStatus = 'all'; // 'all', 'pending', 'approved', 'rejected'
  String _searchQuery = '';
  final _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final userId = _authService.currentUser?.uid ?? '';

    return Scaffold(
      appBar: AppBar(
        title: const Text('Minhas Horas Extras'),
        actions: [
          IconButton(
            icon: const Icon(Icons.add_circle_outline_rounded),
            tooltip: 'Nova Solicitação',
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => NewOvertimeRequestScreen(
                    currentUserProfile: widget.currentUserProfile,
                  ),
                ),
              );
            },
          ),
        ],
      ),
      body: StreamBuilder<List<OvertimeRequestModel>>(
        stream: _overtimeService.getMyRequestsStream(userId),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting && !snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          final allRequests = snapshot.data ?? [];

          // Cálculo dos totalizadores
          final pendingCount = allRequests.where((r) => r.isPending).length;
          final approvedCount = allRequests.where((r) => r.isApproved).length;
          final totalApprovedMinutes = allRequests
              .where((r) => r.isApproved)
              .fold<int>(0, (sum, r) => sum + r.totalMinutes);

          // Filtragem
          final filtered = allRequests.where((r) {
            // Filtro de status
            if (_filterStatus != 'all' && r.status != _filterStatus) {
              return false;
            }
            // Filtro de busca textual
            if (_searchQuery.isNotEmpty) {
              final query = _searchQuery.toLowerCase();
              final matchName = r.employeeName.toLowerCase().contains(query);
              final matchReason = r.reason.toLowerCase().contains(query);
              final matchDate = r.formattedDate.contains(query);
              return matchName || matchReason || matchDate;
            }
            return true;
          }).toList();

          return Column(
            children: [
              // Cards de Resumo no Topo
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: _buildSummaryCard(
                        'Pendentes',
                        '$pendingCount',
                        AppColors.pending,
                        AppColors.pendingLight,
                        Icons.hourglass_top_rounded,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _buildSummaryCard(
                        'Aprovadas',
                        '$approvedCount',
                        AppColors.approved,
                        AppColors.approvedLight,
                        Icons.check_circle_rounded,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _buildSummaryCard(
                        'Total Horas',
                        DateTimeUtils.formatDecimalHours(totalApprovedMinutes),
                        AppColors.primary,
                        AppColors.primaryContainer,
                        Icons.access_time_filled_rounded,
                      ),
                    ),
                  ],
                ),
              ),

              // Barra de Pesquisa e Filtros
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: Column(
                  children: [
                    TextField(
                      controller: _searchController,
                      onChanged: (val) => setState(() => _searchQuery = val.trim()),
                      decoration: InputDecoration(
                        hintText: 'Buscar por data, motivo ou colaborador...',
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
                    const SizedBox(height: 8),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          _buildFilterChip('Todas (${allRequests.length})', 'all'),
                          const SizedBox(width: 6),
                          _buildFilterChip('Pendentes ($pendingCount)', AppConstants.statusPending),
                          const SizedBox(width: 6),
                          _buildFilterChip('Aprovadas ($approvedCount)', AppConstants.statusApproved),
                          const SizedBox(width: 6),
                          _buildFilterChip(
                            'Reprovadas (${allRequests.where((r) => r.isRejected).length})',
                            AppConstants.statusRejected,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              // Lista de Solicitações
              Expanded(
                child: filtered.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.assignment_outlined,
                              size: 64,
                              color: AppColors.textTertiary.withValues(alpha: 0.5),
                            ),
                            const SizedBox(height: 12),
                            Text(
                              allRequests.isEmpty
                                  ? 'Nenhuma solicitação de hora extra ainda'
                                  : 'Nenhuma solicitação encontrada para o filtro',
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                                color: AppColors.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 16),
                            ElevatedButton.icon(
                              onPressed: () {
                                Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) => NewOvertimeRequestScreen(
                                      currentUserProfile: widget.currentUserProfile,
                                    ),
                                  ),
                                );
                              },
                              icon: const Icon(Icons.add),
                              label: const Text('Solicitar Nova Hora Extra'),
                            ),
                          ],
                        ),
                      )
                    : ListView.builder(
                        itemCount: filtered.length,
                        padding: const EdgeInsets.only(bottom: 80, top: 4),
                        itemBuilder: (context, index) {
                          final req = filtered[index];
                          return OvertimeCard(
                            request: req,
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
        },
      ),
    );
  }

  Widget _buildSummaryCard(
    String title,
    String value,
    Color color,
    Color bg,
    IconData icon,
  ) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
      decoration: BoxDecoration(
        color: bg.withValues(alpha: 0.4),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 14, color: color),
              const SizedBox(width: 4),
              Text(
                title,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: color,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            value,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterChip(String label, String value) {
    final isSelected = _filterStatus == value;
    return ChoiceChip(
      label: Text(label),
      selected: isSelected,
      onSelected: (selected) {
        if (selected) setState(() => _filterStatus = value);
      },
      labelStyle: TextStyle(
        fontSize: 12,
        fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
        color: isSelected ? Colors.white : AppColors.textTertiary,
      ),
      selectedColor: AppColors.primary,
      backgroundColor: AppColors.surfaceVariant,
      side: BorderSide(
        color: isSelected ? AppColors.primary : AppColors.border,
      ),
    );
  }
}
