import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../providers/notification_providers.dart';

/// The bell inside each portal's notifications button: the unread count
/// on a blue badge, or — when something needs acting on — a ringing bell
/// with a red badge. Admins' count includes the alerts sent to all admins.
class NotificationBellIcon extends ConsumerWidget {
  const NotificationBellIcon({super.key, this.color = AppColors.navyDeep});

  final Color color;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unread = ref.watch(unreadNotificationCountProvider) +
        (ref.watch(adminBroadcastsProvider).valueOrNull?.length ?? 0);
    final important = ref.watch(importantNotificationsProvider).isNotEmpty;
    return Badge(
      isLabelVisible: unread > 0,
      backgroundColor: important ? AppColors.statusError : AppColors.accent,
      textColor: AppColors.onAccent,
      label: Text(unread > 99 ? '99+' : '$unread'),
      child: Icon(
        important
            ? Icons.notifications_active
            : Icons.notifications_outlined,
        color: important ? AppColors.statusError : color,
      ),
    );
  }
}
