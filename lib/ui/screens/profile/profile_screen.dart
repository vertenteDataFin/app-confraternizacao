import 'package:flutter/material.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_constants.dart';
import '../../../data/models/user_profile_model.dart';
import '../../../data/services/auth_service.dart';
import '../admin/user_management_screen.dart';

class ProfileScreen extends StatefulWidget {
  final UserProfileModel? currentUserProfile;

  const ProfileScreen({
    super.key,
    this.currentUserProfile,
  });

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _authService = AuthService();
  bool _isUpdating = false;

  Future<void> _changeRole(String newRole) async {
    if (widget.currentUserProfile == null) return;

    setState(() => _isUpdating = true);
    try {
      final updated = widget.currentUserProfile!.copyWith(role: newRole);
      await _authService.saveUserProfile(updated);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Perfil alterado para ${updated.roleLabel}!'),
            backgroundColor: AppColors.approved,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro ao atualizar: $e'), backgroundColor: AppColors.rejected),
        );
      }
    } finally {
      if (mounted) setState(() => _isUpdating = false);
    }
  }

  Future<void> _signOut() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Sair do Aplicativo?'),
        content: const Text('Deseja desconectar sua conta deste dispositivo?'),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Cancelar')),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.rejected),
            child: const Text('Sair'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await _authService.signOut();
    }
  }

  @override
  Widget build(BuildContext context) {
    final profile = widget.currentUserProfile;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Meu Perfil & Configurações'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // User Avatar Card
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    CircleAvatar(
                      radius: 36,
                      backgroundColor: AppColors.primaryContainer,
                      child: Text(
                        profile?.name.isNotEmpty == true ? profile!.name[0].toUpperCase() : 'U',
                        style: const TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.bold,
                          color: AppColors.primary,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      profile?.name ?? 'Usuário',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      profile?.email ?? '',
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                      decoration: BoxDecoration(
                        color: AppColors.primaryContainer,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        profile?.roleLabel ?? 'Colaborador',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: AppColors.primaryDark,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 14),

            // Painel Exclusivo de Gestão do Administrador / RH
            if (profile?.isAdmin == true) ...[
              StreamBuilder<List<UserProfileModel>>(
                stream: _authService.getPendingApprovalsUsersStream(),
                builder: (context, snapshot) {
                  final pendingCount = snapshot.data?.length ?? 0;
                  return Card(
                    color: AppColors.primaryContainer.withValues(alpha: 0.4),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                      side: BorderSide(
                        color: pendingCount > 0 ? AppColors.pending : AppColors.primaryLight,
                        width: pendingCount > 0 ? 1.5 : 1,
                      ),
                    ),
                    child: InkWell(
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => UserManagementScreen(currentUserProfile: profile),
                          ),
                        );
                      },
                      borderRadius: BorderRadius.circular(16),
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: pendingCount > 0 ? AppColors.pendingLight : AppColors.surface,
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                Icons.admin_panel_settings_rounded,
                                color: pendingCount > 0 ? AppColors.pending : AppColors.primary,
                                size: 24,
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Gestão de Usuários & RH',
                                    style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.bold,
                                      color: AppColors.textPrimary,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    pendingCount > 0
                                        ? '$pendingCount ${pendingCount == 1 ? "cadastro pendente de validação" : "cadastros pendentes de validação"}'
                                        : 'Validar novos colaboradores e gestores',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: pendingCount > 0 ? FontWeight.bold : FontWeight.normal,
                                      color: pendingCount > 0 ? AppColors.pending : AppColors.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (pendingCount > 0)
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                decoration: BoxDecoration(
                                  color: AppColors.pending,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Text(
                                  '$pendingCount',
                                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 11),
                                ),
                              ),
                            const SizedBox(width: 6),
                            const Icon(Icons.chevron_right_rounded, color: AppColors.textTertiary),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(height: 14),
            ],

            // Informações Cadastrais
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Dados Profissionais',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: AppColors.primaryDark,
                      ),
                    ),
                    const SizedBox(height: 12),
                    _buildInfoTile(
                      Icons.badge_rounded,
                      'Matrícula / Registro',
                      profile?.registration ?? 'Não informada',
                    ),
                    const Divider(height: 16),
                    _buildInfoTile(
                      Icons.business_rounded,
                      'Setor / Departamento',
                      profile?.department ?? 'Geral',
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 14),

            // Alternância de Papel (Para testes e flexibilidade)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Icon(Icons.swap_horiz_rounded, color: AppColors.primary, size: 20),
                        SizedBox(width: 8),
                        Text(
                          'Alternar Perfil de Acesso',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: AppColors.primaryDark,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Alterne seu perfil para simular a visão de Colaborador, Gestor ou RH:',
                      style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                    ),
                    const SizedBox(height: 12),
                    if (_isUpdating)
                      const Center(child: Padding(padding: EdgeInsets.all(8), child: CircularProgressIndicator()))
                    else
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () => _changeRole(AppConstants.roleEmployee),
                              style: OutlinedButton.styleFrom(
                                backgroundColor: profile?.role == AppConstants.roleEmployee
                                    ? AppColors.primaryContainer
                                    : null,
                              ),
                              child: const Text('Colaborador', style: TextStyle(fontSize: 12)),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () => _changeRole(AppConstants.roleManager),
                              style: OutlinedButton.styleFrom(
                                backgroundColor: profile?.role == AppConstants.roleManager
                                    ? AppColors.primaryContainer
                                    : null,
                              ),
                              child: const Text('Gestor', style: TextStyle(fontSize: 12)),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () => _changeRole(AppConstants.roleAdmin),
                              style: OutlinedButton.styleFrom(
                                backgroundColor: profile?.role == AppConstants.roleAdmin
                                    ? AppColors.primaryContainer
                                    : null,
                              ),
                              child: const Text('Admin/RH', style: TextStyle(fontSize: 12)),
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 14),

            // Informações do Modo Offline
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Icon(Icons.cloud_sync_rounded, color: AppColors.secondary, size: 20),
                        SizedBox(width: 8),
                        Text(
                          'Sincronização & Modo Offline',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: AppColors.primaryDark,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Este aplicativo utiliza persistência local com Cloud Firestore. As solicitações feitas sem sinal de internet são armazenadas em segurança no seu celular e enviadas automaticamente assim que a conexão for restabelecida.',
                      style: TextStyle(fontSize: 12, color: AppColors.textSecondary, height: 1.4),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 20),

            // Botão Sair
            OutlinedButton.icon(
              onPressed: _signOut,
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.rejected,
                side: const BorderSide(color: AppColors.rejected),
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
              icon: const Icon(Icons.logout_rounded),
              label: const Text('Desconectar / Sair'),
            ),

            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoTile(IconData icon, String label, String value) {
    return Row(
      children: [
        Icon(icon, size: 18, color: AppColors.primaryLight),
        const SizedBox(width: 12),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
            const SizedBox(height: 2),
            Text(value, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
          ],
        ),
      ],
    );
  }
}
