import 'package:flutter/material.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_constants.dart';
import '../../../data/models/overtime_request_model.dart';
import '../../../data/models/user_profile_model.dart';
import '../../../data/services/auth_service.dart';
import '../../../data/services/overtime_service.dart';
import '../approvals/approvals_screen.dart';
import '../audit/time_clock_audit_screen.dart';
import '../auth/pending_approval_screen.dart';
import '../profile/profile_screen.dart';
import '../reports/reports_dashboard_screen.dart';
import '../requests/my_requests_screen.dart';
import '../requests/new_overtime_request_screen.dart';

class MainNavigationScreen extends StatefulWidget {
  const MainNavigationScreen({super.key});

  @override
  State<MainNavigationScreen> createState() => _MainNavigationScreenState();
}

class _MainNavigationScreenState extends State<MainNavigationScreen> {
  final _authService = AuthService();
  final _overtimeService = OvertimeService();
  int _currentIndex = 0;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<UserProfileModel?>(
      stream: _authService.userProfileStream(),
      builder: (context, userSnapshot) {
        final profile = userSnapshot.data;
        if (profile != null && (profile.isPendingApproval || profile.isRejected)) {
          return PendingApprovalScreen(profile: profile);
        }

        final role = profile?.role ?? AppConstants.roleEmployee;
        final isStrictManager = role == AppConstants.roleManager;
        final isAdmin = role == AppConstants.roleAdmin;

        return StreamBuilder<List<OvertimeRequestModel>>(
          stream: _overtimeService.getPendingApprovalsStream(
            department: isAdmin ? null : profile?.department,
          ),
          builder: (context, pendingSnapshot) {
            final pendingCount = pendingSnapshot.data?.length ?? 0;

            final List<Widget> screens;
            final List<NavigationDestination> destinations;

            if (isStrictManager) {
              // GESTOR: Central de Aprovações, Auditoria de Ponto, Dashboard e Perfil
              screens = [
                ApprovalsScreen(currentUserProfile: profile),
                TimeClockAuditScreen(currentUserProfile: profile),
                ReportsDashboardScreen(currentUserProfile: profile),
                ProfileScreen(currentUserProfile: profile),
              ];

              destinations = [
                NavigationDestination(
                  icon: Badge(
                    isLabelVisible: pendingCount > 0,
                    label: Text('$pendingCount', style: const TextStyle(fontSize: 10)),
                    child: const Icon(Icons.pending_actions_rounded),
                  ),
                  selectedIcon: Badge(
                    isLabelVisible: pendingCount > 0,
                    label: Text('$pendingCount', style: const TextStyle(fontSize: 10)),
                    child: const Icon(Icons.pending_actions_rounded, color: AppColors.primary),
                  ),
                  label: 'Solicitações',
                ),
                const NavigationDestination(
                  icon: Icon(Icons.rule_rounded),
                  selectedIcon: Icon(Icons.rule_rounded, color: AppColors.primary),
                  label: 'Auditoria Ponto',
                ),
                const NavigationDestination(
                  icon: Icon(Icons.bar_chart_rounded),
                  selectedIcon: Icon(Icons.bar_chart_rounded, color: AppColors.primary),
                  label: 'Dashboard',
                ),
                const NavigationDestination(
                  icon: Icon(Icons.person_outline_rounded),
                  selectedIcon: Icon(Icons.person_rounded, color: AppColors.primary),
                  label: 'Perfil',
                ),
              ];
            } else if (isAdmin) {
              // ADMIN / RH: Aprovações, Auditoria de Ponto, Solicitar, Dashboard e Perfil
              screens = [
                ApprovalsScreen(currentUserProfile: profile),
                TimeClockAuditScreen(currentUserProfile: profile),
                NewOvertimeRequestScreen(currentUserProfile: profile),
                ReportsDashboardScreen(currentUserProfile: profile),
                ProfileScreen(currentUserProfile: profile),
              ];

              destinations = [
                NavigationDestination(
                  icon: Badge(
                    isLabelVisible: pendingCount > 0,
                    label: Text('$pendingCount', style: const TextStyle(fontSize: 10)),
                    child: const Icon(Icons.pending_actions_rounded),
                  ),
                  selectedIcon: Badge(
                    isLabelVisible: pendingCount > 0,
                    label: Text('$pendingCount', style: const TextStyle(fontSize: 10)),
                    child: const Icon(Icons.pending_actions_rounded, color: AppColors.primary),
                  ),
                  label: 'Central de HE',
                ),
                const NavigationDestination(
                  icon: Icon(Icons.rule_rounded),
                  selectedIcon: Icon(Icons.rule_rounded, color: AppColors.primary),
                  label: 'Auditoria Ponto',
                ),
                const NavigationDestination(
                  icon: Icon(Icons.add_circle_outline_rounded),
                  selectedIcon: Icon(Icons.add_circle_rounded, color: AppColors.primary),
                  label: 'Solicitar',
                ),
                const NavigationDestination(
                  icon: Icon(Icons.bar_chart_rounded),
                  selectedIcon: Icon(Icons.bar_chart_rounded, color: AppColors.primary),
                  label: 'Dashboard',
                ),
                const NavigationDestination(
                  icon: Icon(Icons.person_outline_rounded),
                  selectedIcon: Icon(Icons.person_rounded, color: AppColors.primary),
                  label: 'Perfil',
                ),
              ];
            } else {
              // COLABORADOR: Minhas HE, Solicitar HE e Perfil
              screens = [
                MyRequestsScreen(currentUserProfile: profile),
                NewOvertimeRequestScreen(currentUserProfile: profile),
                ProfileScreen(currentUserProfile: profile),
              ];

              destinations = [
                const NavigationDestination(
                  icon: Icon(Icons.list_alt_rounded),
                  selectedIcon: Icon(Icons.list_alt_rounded, color: AppColors.primary),
                  label: 'Minhas HE',
                ),
                const NavigationDestination(
                  icon: Icon(Icons.add_circle_outline_rounded),
                  selectedIcon: Icon(Icons.add_circle_rounded, color: AppColors.primary),
                  label: 'Solicitar',
                ),
                const NavigationDestination(
                  icon: Icon(Icons.person_outline_rounded),
                  selectedIcon: Icon(Icons.person_rounded, color: AppColors.primary),
                  label: 'Perfil',
                ),
              ];
            }

            final safeIndex = _currentIndex >= screens.length ? 0 : _currentIndex;

            return Scaffold(
              body: IndexedStack(
                index: safeIndex,
                children: screens,
              ),
              bottomNavigationBar: NavigationBar(
                selectedIndex: safeIndex,
                onDestinationSelected: (index) {
                  setState(() => _currentIndex = index);
                },
                backgroundColor: AppColors.surface,
                indicatorColor: AppColors.primaryContainer,
                elevation: 3,
                destinations: destinations,
              ),
            );
          },
        );
      },
    );
  }
}
