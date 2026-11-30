import 'package:flutter/material.dart';
import '../../core/constants/app_colors.dart';

class SyncStatusIndicator extends StatelessWidget {
  final bool isOfflinePending;

  const SyncStatusIndicator({
    super.key,
    required this.isOfflinePending,
  });

  @override
  Widget build(BuildContext context) {
    if (isOfflinePending) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
        decoration: BoxDecoration(
          color: AppColors.offlineLight,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: AppColors.offline.withValues(alpha: 0.3)),
        ),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.cloud_off_rounded, size: 12, color: AppColors.offline),
            SizedBox(width: 4),
            Text(
              'Offline (Pendente Sync)',
              style: TextStyle(
                color: AppColors.offline,
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
      decoration: BoxDecoration(
        color: AppColors.syncedLight,
        borderRadius: BorderRadius.circular(6),
      ),
      child: const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.cloud_done_rounded, size: 12, color: AppColors.synced),
          SizedBox(width: 4),
          Text(
            'Sincronizado',
            style: TextStyle(
              color: AppColors.synced,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
