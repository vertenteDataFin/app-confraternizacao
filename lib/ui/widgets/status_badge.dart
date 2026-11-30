import 'package:flutter/material.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_constants.dart';

class StatusBadge extends StatelessWidget {
  final String status;
  final bool compact;

  const StatusBadge({
    super.key,
    required this.status,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    Color bg;
    Color fg;
    IconData icon;
    String label;

    switch (status) {
      case AppConstants.statusApproved:
        bg = AppColors.approvedLight;
        fg = AppColors.approved;
        icon = Icons.check_circle_rounded;
        label = 'Aprovada';
        break;
      case AppConstants.statusRejected:
        bg = AppColors.rejectedLight;
        fg = AppColors.rejected;
        icon = Icons.cancel_rounded;
        label = 'Reprovada';
        break;
      case AppConstants.statusCancelled:
        bg = AppColors.cancelledLight;
        fg = AppColors.cancelled;
        icon = Icons.do_not_disturb_on_rounded;
        label = 'Cancelada';
        break;
      case AppConstants.statusPending:
      default:
        bg = AppColors.pendingLight;
        fg = AppColors.pending;
        icon = Icons.hourglass_top_rounded;
        label = 'Pendente';
        break;
    }

    if (compact) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(6),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 13, color: fg),
            const SizedBox(width: 4),
            Text(
              label,
              style: TextStyle(
                color: fg,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: fg),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              color: fg,
              fontSize: 13,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }
}
