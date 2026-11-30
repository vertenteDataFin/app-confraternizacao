import 'package:flutter/material.dart';
import '../../../core/constants/app_colors.dart';
import '../../../data/models/user_profile_model.dart';
import '../../../data/services/auth_service.dart';

class PendingApprovalScreen extends StatelessWidget {
  final UserProfileModel profile;

  const PendingApprovalScreen({
    super.key,
    required this.profile,
  });

  @override
  Widget build(BuildContext context) {
    final authService = AuthService();
    final isRejected = profile.isRejected;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(isRejected ? 'Cadastro Não Aprovado' : 'Validação de Cadastro'),
        actions: [
          IconButton(
            icon: const Icon(Icons.logout_rounded),
            tooltip: 'Sair da conta',
            onPressed: () => authService.signOut(),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                // Highlight icon
                Container(
                  width: 90,
                  height: 90,
                  decoration: BoxDecoration(
                    color: isRejected ? AppColors.rejectedLight : AppColors.pendingLight,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: (isRejected ? AppColors.rejected : AppColors.pending).withValues(alpha: 0.3),
                      width: 3,
                    ),
                  ),
                  child: Icon(
                    isRejected ? Icons.block_rounded : Icons.hourglass_top_rounded,
                    size: 46,
                    color: isRejected ? AppColors.rejected : AppColors.pending,
                  ),
                ),
                const SizedBox(height: 24),

                // Title
                Text(
                  isRejected ? 'Cadastro Recusado' : 'Cadastro em Análise',
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 10),

                // Subtitle
                Text(
                  isRejected
                      ? 'Olá, ${profile.name}! Sua solicitação de acesso não foi validada pelo setor de Recursos Humanos / Administração.'
                      : (profile.isProvisional
                          ? 'Olá, ${profile.name}! Como seu registro é novo e ainda não consta no fechamento da folha atual, sua conta provisória passará por uma rápida validação do RH.'
                          : 'Olá, ${profile.name}! Sua solicitação de acesso como Gestor / Aprovador foi enviada para validação do RH.'),
                  style: const TextStyle(
                    fontSize: 14,
                    color: AppColors.textSecondary,
                    height: 1.4,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 24),

                // Info Box
                Card(
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                    side: const BorderSide(color: AppColors.border),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Row(
                          children: [
                            Icon(Icons.info_outline, size: 18, color: AppColors.primary),
                            SizedBox(width: 8),
                            Text(
                              'Detalhes do Registro',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                                color: AppColors.primaryDark,
                              ),
                            ),
                          ],
                        ),
                        const Divider(height: 20),
                        _buildDetailRow('Nome:', profile.name),
                        const SizedBox(height: 8),
                        _buildDetailRow('E-mail:', profile.email),
                        const SizedBox(height: 8),
                        _buildDetailRow('Matrícula:', profile.registration),
                        const SizedBox(height: 8),
                        _buildDetailRow('Setor:', profile.department),
                        const SizedBox(height: 8),
                        _buildDetailRow(
                          'Status:',
                          isRejected
                              ? 'Recusado'
                              : (profile.isProvisional ? 'Colaborador Novo (Provisório)' : 'Gestor Solicitado'),
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 20),

                // Notice Banner
                if (isRejected) ...[
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.rejectedLight,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.rejected.withValues(alpha: 0.3)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Row(
                          children: [
                            Icon(Icons.error_outline_rounded, color: AppColors.rejected, size: 20),
                            SizedBox(width: 8),
                            Text(
                              'Motivo Informado pelo RH:',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: AppColors.rejected,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          profile.rejectionReason?.isNotEmpty == true
                              ? profile.rejectionReason!
                              : 'Cadastro não confirmado com a administração da fazenda.',
                          style: const TextStyle(
                            fontSize: 13,
                            color: AppColors.textPrimary,
                            height: 1.4,
                          ),
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Caso considere isto um equívoco, procure o departamento de Recursos Humanos presencialmente para alinhamento.',
                          style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
                        ),
                      ],
                    ),
                  ),
                ] else ...[
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.primaryContainer.withValues(alpha: 0.5),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.primaryLight.withValues(alpha: 0.3)),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(Icons.shield_outlined, color: AppColors.primary, size: 20),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            profile.isProvisional
                                ? 'Assim que o Administrador / RH validar seu vínculo na fazenda, seu aplicativo será liberado automaticamente em tempo real nesta mesma tela.'
                                : 'Por motivos de governança e segurança, todo perfil com poder de aprovação de horas extras precisa ser previamente validado pelo Administrador / RH antes da liberação.',
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.textPrimary,
                              height: 1.4,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],

                const SizedBox(height: 32),

                // Logout button
                OutlinedButton.icon(
                  onPressed: () => authService.signOut(),
                  icon: const Icon(Icons.logout_rounded, size: 18),
                  label: const Text('Voltar para o Login'),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDetailRow(String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
        ),
        Text(
          value,
          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.textPrimary),
        ),
      ],
    );
  }
}
