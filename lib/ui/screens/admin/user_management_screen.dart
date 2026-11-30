import 'package:flutter/material.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_constants.dart';
import '../../../data/models/user_profile_model.dart';
import '../../../data/services/auth_service.dart';

class UserManagementScreen extends StatefulWidget {
  final UserProfileModel? currentUserProfile;

  const UserManagementScreen({
    super.key,
    this.currentUserProfile,
  });

  @override
  State<UserManagementScreen> createState() => _UserManagementScreenState();
}

class _UserManagementScreenState extends State<UserManagementScreen> {
  final _authService = AuthService();
  final _searchController = TextEditingController();

  String _searchQuery = '';
  String _roleFilter = 'Todos';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  /// Diálogo onde o ADM/RH valida obrigatoriamente se o setor informado está correto antes de aprovar
  Future<void> _showValidateAndApproveDialog(UserProfileModel user, {bool asManager = true}) async {
    final adminName = widget.currentUserProfile?.name ?? 'Administrador/RH';
    String selectedDepartment = AppConstants.departments.contains(user.department)
        ? user.department
        : AppConstants.departments.first;
    String selectedRole = asManager ? AppConstants.roleManager : user.role;

    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return AlertDialog(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
              title: Row(
                children: [
                  Icon(
                    asManager ? Icons.verified_user_rounded : Icons.check_circle_outline_rounded,
                    color: AppColors.primary,
                    size: 24,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      asManager ? 'Validar & Autorizar Gestor' : 'Validar Colaborador',
                      style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Resumo do usuário
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceVariant.withValues(alpha: 0.6),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(user.name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                          const SizedBox(height: 2),
                          Text('${user.email} • Matrícula: ${user.registration.isNotEmpty ? user.registration : "N/A"}', style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Validação / Correção do Setor
                    const Row(
                      children: [
                        Icon(Icons.domain_rounded, size: 18, color: AppColors.primary),
                        SizedBox(width: 6),
                        Text(
                          'Setor de Responsabilidade:',
                          style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: AppColors.primaryDark),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Confirme ou corrija o setor para que o gestor aprove apenas solicitações da sua área:',
                      style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
                    ),
                    const SizedBox(height: 8),
                    DropdownButtonFormField<String>(
                      initialValue: selectedDepartment,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        border: OutlineInputBorder(),
                      ),
                      items: AppConstants.departments.map((dep) {
                        final isOriginal = dep == user.department;
                        return DropdownMenuItem(
                          value: dep,
                          child: Text(
                            '$dep${isOriginal ? " (Informado)" : ""}',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: isOriginal ? FontWeight.bold : FontWeight.normal,
                            ),
                          ),
                        );
                      }).toList(),
                      onChanged: (val) {
                        if (val != null) setModalState(() => selectedDepartment = val);
                      },
                    ),

                    const SizedBox(height: 16),

                    // Tipo de Perfil / Permissão
                    const Text(
                      'Perfil a Conceder:',
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: AppColors.primaryDark),
                    ),
                    const SizedBox(height: 6),
                    DropdownButtonFormField<String>(
                      initialValue: selectedRole,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        border: OutlineInputBorder(),
                      ),
                      items: const [
                        DropdownMenuItem(
                          value: AppConstants.roleManager,
                          child: Text('👔 Gestor / Aprovador de Horas do Setor', style: TextStyle(fontSize: 13)),
                        ),
                        DropdownMenuItem(
                          value: AppConstants.roleEmployee,
                          child: Text('👤 Colaborador Padrão (Sem aprovação)', style: TextStyle(fontSize: 13)),
                        ),
                        DropdownMenuItem(
                          value: AppConstants.roleAdmin,
                          child: Text('🛡️ Administrador / RH Geral', style: TextStyle(fontSize: 13)),
                        ),
                      ],
                      onChanged: (val) {
                        if (val != null) setModalState(() => selectedRole = val);
                      },
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  child: const Text('Cancelar'),
                ),
                ElevatedButton.icon(
                  onPressed: () {
                    Navigator.of(ctx).pop({
                      'department': selectedDepartment,
                      'role': selectedRole,
                    });
                  },
                  style: ElevatedButton.styleFrom(backgroundColor: AppColors.approved, foregroundColor: Colors.white),
                  icon: const Icon(Icons.check, size: 18),
                  label: const Text('Confirmar & Liberar'),
                ),
              ],
            );
          },
        );
      },
    );

    if (result != null && mounted) {
      try {
        final confirmedDept = result['department'] as String;
        final confirmedRole = result['role'] as String;

        await _authService.approveUser(
          uid: user.uid,
          approvedByName: adminName,
          updatedDepartment: confirmedDept,
          updatedRole: confirmedRole,
        );

        if (mounted) {
          final isRoleManager = confirmedRole == AppConstants.roleManager;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Row(
                children: [
                  const Icon(Icons.check_circle, color: Colors.white, size: 18),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      isRoleManager
                          ? 'Gestor ${user.name} aprovado para o setor "$confirmedDept"!'
                          : 'Cadastro de ${user.name} validado para o setor "$confirmedDept"!',
                    ),
                  ),
                ],
              ),
              backgroundColor: AppColors.approved,
              duration: const Duration(seconds: 4),
            ),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Erro ao validar cadastro: $e'), backgroundColor: AppColors.rejected),
          );
        }
      }
    }
  }

  Future<void> _rejectUser(UserProfileModel user) async {
    final adminName = widget.currentUserProfile?.name ?? 'Administrador/RH';
    final reasonController = TextEditingController();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.block_rounded, color: AppColors.rejected, size: 22),
            SizedBox(width: 8),
            Text('Recusar Cadastro?'),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Tem certeza que deseja recusar o cadastro de ${user.name} (Matrícula: ${user.registration.isNotEmpty ? user.registration : "N/A"})?',
              style: const TextStyle(fontSize: 14),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: reasonController,
              decoration: const InputDecoration(
                labelText: 'Motivo da recusa (opcional)',
                hintText: 'Ex: Setor incorreto, não localizado no quadro...',
                border: OutlineInputBorder(),
              ),
              maxLines: 2,
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Cancelar')),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.rejected, foregroundColor: Colors.white),
            child: const Text('Confirmar Recusa'),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      try {
        await _authService.rejectUser(
          uid: user.uid,
          rejectedByName: adminName,
          reason: reasonController.text.trim().isNotEmpty
              ? reasonController.text.trim()
              : 'Cadastro não validado pelo Administrador / RH.',
        );
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Cadastro de ${user.name} recusado com sucesso.'),
              backgroundColor: AppColors.rejected,
            ),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Erro ao recusar cadastro: $e'), backgroundColor: AppColors.rejected),
          );
        }
      }
    }
  }

  Future<void> _demoteToEmployee(UserProfileModel user) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Definir como Colaborador?'),
        content: Text(
          'Deseja cadastrar ${user.name} como Colaborador padrão (sem permissão de aprovação de horas)?',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Cancelar')),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary),
            child: const Text('Confirmar'),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      try {
        await _authService.updateUserRoleAndApproval(
          uid: user.uid,
          newRole: AppConstants.roleEmployee,
          isApproved: true,
        );
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('${user.name} definido como Colaborador.'),
              backgroundColor: AppColors.primary,
            ),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Erro ao atualizar: $e'), backgroundColor: AppColors.rejected),
          );
        }
      }
    }
  }

  Future<void> _deleteUser(UserProfileModel user) async {
    // Validação de segurança: Não permitir excluir a si próprio
    final currentUid = widget.currentUserProfile?.uid ?? _authService.currentUser?.uid;
    if (user.uid == currentUid) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Você não pode excluir a sua própria conta de administrador.'),
          backgroundColor: AppColors.rejected,
        ),
      );
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Row(
          children: [
            Icon(Icons.delete_forever_rounded, color: AppColors.rejected, size: 24),
            SizedBox(width: 8),
            Text('Excluir Usuário?'),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.surfaceVariant.withValues(alpha: 0.6),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(user.name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                  const SizedBox(height: 2),
                  Text(
                    '${user.email} • Matrícula: ${user.registration.isNotEmpty ? user.registration : "N/A"}',
                    style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Setor: ${user.department} • Perfil: ${user.roleLabel}',
                    style: const TextStyle(fontSize: 12, color: AppColors.primaryDark, fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            const Text(
              'Atenção: Esta ação é definitiva e removerá o cadastro do usuário do sistema.',
              style: TextStyle(fontSize: 13, color: AppColors.rejected, fontWeight: FontWeight.w500),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancelar'),
          ),
          ElevatedButton.icon(
            onPressed: () => Navigator.of(ctx).pop(true),
            icon: const Icon(Icons.delete_forever_rounded, size: 16),
            label: const Text('Excluir Definitivamente'),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.rejected,
              foregroundColor: Colors.white,
            ),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      try {
        await _authService.deleteUser(user.uid);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Usuário ${user.name} excluído com sucesso.'),
              backgroundColor: AppColors.approved,
            ),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Erro ao excluir usuário: $e'), backgroundColor: AppColors.rejected),
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Gestão de Usuários & RH'),
          bottom: TabBar(
            indicatorColor: Colors.white,
            indicatorWeight: 3,
            labelColor: Colors.white,
            unselectedLabelColor: const Color(0xFFC0C4B7),
            labelStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
            tabs: [
              Tab(
                icon: StreamBuilder<List<UserProfileModel>>(
                  stream: _authService.getPendingApprovalsUsersStream(),
                  builder: (context, snapshot) {
                    final count = snapshot.data?.length ?? 0;
                    return Badge(
                      isLabelVisible: count > 0,
                      label: Text('$count', style: const TextStyle(fontSize: 10, color: Colors.white)),
                      backgroundColor: AppColors.pending,
                      child: const Icon(Icons.verified_user_rounded),
                    );
                  },
                ),
                text: 'Aprovações Pendentes',
              ),
              const Tab(
                icon: Icon(Icons.people_alt_rounded),
                text: 'Todos os Usuários',
              ),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            // Tab 1: Aprovações Pendentes (Novos Colaboradores e Gestores)
            _buildPendingApprovalsTab(),

            // Tab 2: Todos os Usuários
            _buildAllUsersTab(),
          ],
        ),
      ),
    );
  }

  Widget _buildPendingApprovalsTab() {
    return StreamBuilder<List<UserProfileModel>>(
      stream: _authService.getPendingApprovalsUsersStream(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting && !snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }

        final pendingUsers = snapshot.data ?? [];

        if (pendingUsers.isEmpty) {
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
                    Icons.check_circle_outline_rounded,
                    size: 54,
                    color: AppColors.approved,
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Nenhuma Aprovação Pendente',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Todos os cadastros e novos colaboradores estão validados.',
                  style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
                ),
              ],
            ),
          );
        }

        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: pendingUsers.length,
          itemBuilder: (context, index) {
            final user = pendingUsers[index];
            final isManagerRequest = user.role == AppConstants.roleManager;
            final isProvisional = user.isProvisional;

            return Card(
              margin: const EdgeInsets.only(bottom: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: BorderSide(color: AppColors.pending.withValues(alpha: 0.4), width: 1.5),
              ),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        CircleAvatar(
                          radius: 22,
                          backgroundColor: AppColors.pendingLight,
                          child: Text(
                            user.name.isNotEmpty ? user.name[0].toUpperCase() : 'U',
                            style: const TextStyle(
                              color: AppColors.pending,
                              fontWeight: FontWeight.bold,
                              fontSize: 18,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                user.name,
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                user.email,
                                style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: AppColors.pendingLight,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            isProvisional ? 'Novo / Provisório' : 'Gestor Solicitado',
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: AppColors.pending,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const Divider(height: 20),
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('Matrícula', style: TextStyle(fontSize: 11, color: AppColors.textSecondary)),
                              Text(
                                user.registration.isNotEmpty ? user.registration : 'Não informada',
                                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                              ),
                            ],
                          ),
                        ),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('Setor Informado', style: TextStyle(fontSize: 11, color: AppColors.textSecondary)),
                              Text(
                                user.department,
                                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.primaryDark),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    if (isProvisional) ...[
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: AppColors.surfaceVariant.withValues(alpha: 0.6),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Row(
                          children: [
                            Icon(Icons.person_add_alt_1_rounded, size: 16, color: AppColors.textSecondary),
                            SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                'Colaborador recém-admitido / fora do fechamento da folha.',
                                style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),

                    if (isManagerRequest) ...[
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () => _demoteToEmployee(user),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: AppColors.textSecondary,
                                padding: const EdgeInsets.symmetric(vertical: 10),
                              ),
                              child: const Text('Tornar Colaborador', style: TextStyle(fontSize: 12)),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: ElevatedButton.icon(
                              onPressed: () => _showValidateAndApproveDialog(user, asManager: true),
                              icon: const Icon(Icons.check_circle_outline, size: 16),
                              label: const Text('Validar Setor & Autorizar', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.approved,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(vertical: 10),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () => _rejectUser(user),
                              icon: const Icon(Icons.block_rounded, size: 16, color: AppColors.rejected),
                              label: const Text('Recusar Cadastro', style: TextStyle(fontSize: 12, color: AppColors.rejected, fontWeight: FontWeight.bold)),
                              style: OutlinedButton.styleFrom(
                                side: const BorderSide(color: AppColors.rejectedLight, width: 1.5),
                                padding: const EdgeInsets.symmetric(vertical: 10),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          IconButton(
                            onPressed: () => _deleteUser(user),
                            icon: const Icon(Icons.delete_outline_rounded, color: AppColors.rejected, size: 20),
                            tooltip: 'Excluir definitivamente',
                            style: IconButton.styleFrom(
                              backgroundColor: AppColors.rejectedLight.withValues(alpha: 0.3),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                            ),
                          ),
                        ],
                      ),
                    ] else ...[
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () => _rejectUser(user),
                              icon: const Icon(Icons.close_rounded, size: 16, color: AppColors.rejected),
                              label: const Text('Recusar', style: TextStyle(fontSize: 12, color: AppColors.rejected, fontWeight: FontWeight.bold)),
                              style: OutlinedButton.styleFrom(
                                side: const BorderSide(color: AppColors.rejectedLight, width: 1.5),
                                padding: const EdgeInsets.symmetric(vertical: 10),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          IconButton(
                            onPressed: () => _deleteUser(user),
                            icon: const Icon(Icons.delete_outline_rounded, color: AppColors.rejected, size: 20),
                            tooltip: 'Excluir definitivamente',
                            style: IconButton.styleFrom(
                              backgroundColor: AppColors.rejectedLight.withValues(alpha: 0.3),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            flex: 2,
                            child: ElevatedButton.icon(
                              onPressed: () => _showValidateAndApproveDialog(user, asManager: false),
                              icon: const Icon(Icons.check_circle_outline, size: 16),
                              label: const Text('Validar Setor & Liberar', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.approved,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(vertical: 10),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildAllUsersTab() {
    return StreamBuilder<List<UserProfileModel>>(
      stream: _authService.getAllUsersStream(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting && !snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }

        final allUsers = snapshot.data ?? [];
        final filteredUsers = allUsers.where((u) {
          if (_roleFilter == 'Gestores' && !u.isManager) return false;
          if (_roleFilter == 'Colaboradores' && !u.isEmployee) return false;
          if (_roleFilter == 'Admins' && !u.isAdmin) return false;
          if (_roleFilter == 'Recusados' && !u.isRejected) return false;

          if (_searchQuery.isNotEmpty) {
            final q = _searchQuery.toLowerCase();
            final matchName = u.name.toLowerCase().contains(q);
            final matchEmail = u.email.toLowerCase().contains(q);
            final matchReg = u.registration.toLowerCase().contains(q);
            final matchDept = u.department.toLowerCase().contains(q);
            return matchName || matchEmail || matchReg || matchDept;
          }
          return true;
        }).toList();

        return Column(
          children: [
            // Search & Filter
            Container(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              color: AppColors.surface,
              child: Column(
                children: [
                  TextField(
                    controller: _searchController,
                    onChanged: (v) => setState(() => _searchQuery = v.trim()),
                    decoration: InputDecoration(
                      hintText: 'Buscar usuário por nome, e-mail ou matrícula...',
                      prefixIcon: const Icon(Icons.search, size: 20),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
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
                  const SizedBox(height: 8),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: ['Todos', 'Gestores', 'Colaboradores', 'Admins', 'Recusados'].map((roleOpt) {
                        final isSelected = _roleFilter == roleOpt;
                        return Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: ChoiceChip(
                            label: Text(roleOpt),
                            selected: isSelected,
                            onSelected: (selected) {
                              if (selected) setState(() => _roleFilter = roleOpt);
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
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),

            // Users List
            Expanded(
              child: filteredUsers.isEmpty
                  ? const Center(
                      child: Text('Nenhum usuário encontrado.', style: TextStyle(color: AppColors.textSecondary)),
                    )
                  : LayoutBuilder(
                      builder: (context, constraints) {
                        final isWide = constraints.maxWidth >= 768;

                        if (isWide) {
                          final rowCount = (filteredUsers.length / 2).ceil();
                          return ListView.builder(
                            padding: const EdgeInsets.all(16),
                            itemCount: rowCount,
                            itemBuilder: (context, rowIndex) {
                              final firstIdx = rowIndex * 2;
                              final secondIdx = firstIdx + 1;
                              return Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    child: _buildUserCard(filteredUsers[firstIdx]),
                                  ),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    child: secondIdx < filteredUsers.length
                                        ? _buildUserCard(filteredUsers[secondIdx])
                                        : const SizedBox.shrink(),
                                  ),
                                ],
                              );
                            },
                          );
                        }

                        return ListView.builder(
                          padding: const EdgeInsets.all(16),
                          itemCount: filteredUsers.length,
                          itemBuilder: (context, index) {
                            return _buildUserCard(filteredUsers[index]);
                          },
                        );
                      },
                    ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildUserCard(UserProfileModel user) {
    final isRejected = user.isRejected;

    return Card(
      margin: const EdgeInsets.only(bottom: 14),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: isRejected
              ? AppColors.rejected.withValues(alpha: 0.35)
              : (user.isManager
                  ? AppColors.primary.withValues(alpha: 0.35)
                  : AppColors.border),
          width: 1.2,
        ),
      ),
      color: AppColors.surface,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            // TOPO: Avatar Circular + Nome e Rótulo de Cargo (Semelhante ao Mockup)
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                CircleAvatar(
                  radius: 26,
                  backgroundColor: isRejected
                      ? AppColors.rejectedLight
                      : (user.isManager
                          ? (user.isApproved ? AppColors.primary : AppColors.pending)
                          : (user.isProvisional && !user.isApproved
                              ? AppColors.pending
                              : AppColors.primaryContainer)),
                  child: Text(
                    user.name.trim().isNotEmpty ? user.name.trim()[0].toUpperCase() : 'U',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: isRejected
                          ? AppColors.rejected
                          : (user.isManager
                              ? Colors.white
                              : (user.isProvisional && !user.isApproved
                                  ? Colors.white
                                  : AppColors.primaryDark)),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        user.name,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: AppColors.textPrimary,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: isRejected
                                  ? AppColors.rejectedLight
                                  : (user.isManager
                                      ? (user.isApproved ? AppColors.primaryContainer : AppColors.pendingLight)
                                      : (user.isProvisional && !user.isApproved ? AppColors.pendingLight : AppColors.surfaceVariant)),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              user.roleLabel,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: isRejected
                                    ? AppColors.rejected
                                    : (user.isManager
                                        ? (user.isApproved ? AppColors.primaryDark : AppColors.pending)
                                        : (user.isProvisional && !user.isApproved ? AppColors.pending : AppColors.textSecondary)),
                              ),
                            ),
                          ),
                          if (user.isAdmin)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: AppColors.primaryDark.withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: const Text(
                                'RH / Admin',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  color: AppColors.primaryDark,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),

            const SizedBox(height: 14),

            // MEIO: Faixas horizontais de dados (E-mail, Matrícula, Setor e Status)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: AppColors.surfaceVariant.withValues(alpha: 0.5),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.border.withValues(alpha: 0.7)),
              ),
              child: Column(
                children: [
                  // Linha 1: E-mail e Matrícula
                  Row(
                    children: [
                      const Icon(Icons.email_outlined, size: 15, color: AppColors.textSecondary),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          user.email.isNotEmpty ? user.email : 'Sem e-mail',
                          style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 8),
                      const Icon(Icons.badge_outlined, size: 15, color: AppColors.textSecondary),
                      const SizedBox(width: 4),
                      Text(
                        user.registration.isNotEmpty ? 'Mat: ${user.registration}' : 'Mat: N/A',
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.textPrimary),
                      ),
                    ],
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 6),
                    child: Divider(height: 1, color: AppColors.border),
                  ),
                  // Linha 2: Setor e Status Ativo/Pendente/Recusado
                  Row(
                    children: [
                      const Icon(Icons.domain_rounded, size: 15, color: AppColors.primaryDark),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          user.department.isNotEmpty ? user.department : 'Setor não definido',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: AppColors.primaryDark,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: isRejected
                              ? AppColors.rejectedLight
                              : (user.isApproved ? AppColors.approvedLight : AppColors.pendingLight),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              isRejected
                                  ? Icons.cancel_rounded
                                  : (user.isApproved ? Icons.check_circle_rounded : Icons.hourglass_top_rounded),
                              size: 12,
                              color: isRejected
                                  ? AppColors.rejected
                                  : (user.isApproved ? AppColors.approved : AppColors.pending),
                            ),
                            const SizedBox(width: 4),
                            Text(
                              isRejected ? 'Recusado' : (user.isApproved ? 'Ativo' : 'Pendente'),
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: isRejected
                                    ? AppColors.rejected
                                    : (user.isApproved ? AppColors.approved : AppColors.pending),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            // Se tiver motivo de recusa, exibe alerta informativo
            if (isRejected && (user.rejectionReason?.isNotEmpty ?? false)) ...[
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.rejectedLight.withValues(alpha: 0.6),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: AppColors.rejectedLight),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.info_outline_rounded, size: 14, color: AppColors.rejected),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'Motivo: ${user.rejectionReason}',
                        style: const TextStyle(fontSize: 11, color: AppColors.rejected, fontWeight: FontWeight.w500),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
            ],

            const SizedBox(height: 12),
            const Divider(height: 1, color: AppColors.border),
            const SizedBox(height: 10),

            // RODAPÉ: Botões de Edição e Exclusão 100% Responsivos
            LayoutBuilder(
              builder: (context, btnConstraints) {
                final isVeryCompact = btnConstraints.maxWidth < 280;

                final editButton = OutlinedButton.icon(
                  onPressed: () => _showValidateAndApproveDialog(
                    user,
                    asManager: user.role == AppConstants.roleManager,
                  ),
                  icon: Icon(
                    isRejected ? Icons.lock_open_rounded : Icons.edit_note_rounded,
                    size: 16,
                    color: isRejected ? AppColors.pending : AppColors.primary,
                  ),
                  label: Text(
                    isRejected ? 'Reativar / Ajustar' : 'Ajustar Setor / Cargo',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: isRejected ? AppColors.pending : AppColors.primaryDark,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(
                      color: isRejected
                          ? AppColors.pending.withValues(alpha: 0.5)
                          : AppColors.primaryLight,
                    ),
                    backgroundColor: isRejected
                        ? AppColors.pendingLight.withValues(alpha: 0.3)
                        : AppColors.surfaceVariant.withValues(alpha: 0.4),
                    padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 10),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                );

                final deleteButton = OutlinedButton.icon(
                  onPressed: () => _deleteUser(user),
                  icon: const Icon(
                    Icons.delete_outline_rounded,
                    size: 16,
                    color: AppColors.rejected,
                  ),
                  label: const Text(
                    'Excluir',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: AppColors.rejected,
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: AppColors.rejectedLight, width: 1.5),
                    backgroundColor: AppColors.rejectedLight.withValues(alpha: 0.4),
                    padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 10),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                );

                if (isVeryCompact) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      editButton,
                      const SizedBox(height: 6),
                      deleteButton,
                    ],
                  );
                }

                return Row(
                  children: [
                    Expanded(
                      flex: 3,
                      child: editButton,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      flex: 2,
                      child: deleteButton,
                    ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
