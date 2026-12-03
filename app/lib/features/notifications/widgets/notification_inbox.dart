import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/enums/app_enums.dart';
import '../../../core/models/app_notification.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_radius.dart';
import '../../../core/theme/app_shadow.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/relative_time.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/error_retry.dart';
import '../../../core/widgets/loading_skeleton.dart';
import '../providers/notification_providers.dart';

/// The signed-in user's notifications as a card list (doc 22): unread
/// "Action needed" ones first (amber edge), then newest first with unread
/// rows tinted; "Mark all read" in the header. Tapping a row marks it read
/// and opens its [AppNotification.route].
///
/// [limit] caps the rows shown (e.g. a "Recent" preview); null shows all.
class NotificationInbox extends ConsumerWidget {
  const NotificationInbox({super.key, this.limit});

  final int? limit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notifications = ref.watch(myNotificationsProvider);
    final unread = ref.watch(unreadNotificationCountProvider);
    final tt = Theme.of(context).textTheme;

    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: const BoxDecoration(
        color: AppColors.surface,
        borderRadius: AppRadius.md,
        boxShadow: AppShadow.card,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
                AppSpacing.md, AppSpacing.sm, AppSpacing.sm, AppSpacing.sm),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    unread == 0 ? 'All caught up' : '$unread unread',
                    style: tt.titleSmall,
                  ),
                ),
                TextButton(
                  onPressed: unread == 0
                      ? null
                      : () => _run(context,
                          ref.read(notificationActionsProvider.notifier)
                              .markAllRead),
                  child: const Text('Mark all read'),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          notifications.when(
            loading: () => Column(
              children: [
                for (var i = 0; i < 3; i++) LoadingSkeleton.listTile(),
              ],
            ),
            error: (error, _) => ErrorRetry(
              error: error,
              onRetry: () => ref.invalidate(myNotificationsProvider),
            ),
            data: (list) {
              if (list.isEmpty) {
                return const EmptyState(
                  icon: Icons.notifications_none,
                  title: 'No notifications yet',
                  subtitle: 'Job updates, invoices and messages from the '
                      'team will appear here.',
                );
              }
              // Unread first (action-needed at the very top), then what has
              // been seen — under "New" / "Earlier" when there are both, so
              // seen and unseen never blur together.
              bool urgent(AppNotification n) => n.isImportant && !n.isRead;
              final ordered = [
                ...list.where(urgent),
                ...list.where((n) => !n.isRead && !urgent(n)),
                ...list.where((n) => n.isRead),
              ];
              final shown =
                  (limit == null ? ordered : ordered.take(limit!)).toList();
              final fresh = shown.where((n) => !n.isRead).toList();
              final seen = shown.where((n) => n.isRead).toList();
              final grouped = fresh.isNotEmpty && seen.isNotEmpty;
              Widget rows(List<AppNotification> group) => Column(
                    children: [
                      for (final (i, n) in group.indexed) ...[
                        if (i > 0) const Divider(height: 1),
                        _NotificationTile(notification: n),
                      ],
                    ],
                  );
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (grouped) const _GroupLabel('New'),
                  rows(fresh),
                  if (grouped) const _GroupLabel('Earlier'),
                  rows(seen),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  static Future<void> _run(
      BuildContext context, Future<void> Function() action) async {
    try {
      await action();
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not update notifications: $error')),
        );
      }
    }
  }
}

class _NotificationTile extends ConsumerWidget {
  const _NotificationTile({required this.notification});

  final AppNotification notification;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tt = Theme.of(context).textTheme;
    final n = notification;
    final (icon, typeFg, typeBg) = notificationStyle(n.type);
    final urgent = n.isImportant && !n.isRead;
    // Seen: greyed icon and quieter text. Unseen: its colours, a dark
    // title and a blue (or, for action needed, amber) time stamp.
    final seen = n.isRead;
    final fg = seen ? AppColors.textHint : typeFg;
    final bg = seen ? AppColors.scaffold : typeBg;

    return Material(
      color: urgent
          ? AppColors.statusPastDueBg
          : n.isRead
              ? AppColors.surface
              : AppColors.skyTint,
      child: InkWell(
        onTap: () {
          ref
              .read(notificationActionsProvider.notifier)
              .markRead(n)
              .catchError((_) {});
          final route = n.route;
          if (route != null && route.startsWith('/')) {
            openNotificationRoute(context, route);
          }
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md, vertical: AppSpacing.sm + 4),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(color: bg, shape: BoxShape.circle),
                child: Icon(icon, size: 20, color: fg),
              ),
              const SizedBox(width: AppSpacing.sm + 4),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (urgent) ...[
                      const ActionNeededPill(),
                      const SizedBox(height: AppSpacing.xs),
                    ],
                    Text(
                      n.title,
                      style: tt.bodyMedium
                          ?.weight(seen ? FontWeight.w400 : FontWeight.w600)
                          .copyWith(
                        color: seen
                            ? AppColors.textSecondary
                            : AppColors.textPrimary,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (n.body.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        n.body,
                        style: tt.bodySmall?.copyWith(
                          color: seen
                              ? AppColors.textHint
                              : AppColors.textSecondary,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                    if (n.createdAt != null) ...[
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        relativeTime(n.createdAt!),
                        style: tt.bodySmall
                            ?.weight(seen ? FontWeight.w400 : FontWeight.w600)
                            .copyWith(
                          color: seen
                              ? AppColors.textHint
                              : urgent
                                  ? AppColors.statusPastDue
                                  : AppColors.accentDeep,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (!n.isRead)
                Container(
                  width: 10,
                  height: 10,
                  margin: const EdgeInsets.only(
                      left: AppSpacing.sm, top: AppSpacing.xs),
                  decoration: BoxDecoration(
                      color: urgent ? AppColors.statusError : AppColors.accent,
                      shape: BoxShape.circle),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// "New" / "Earlier" above the unseen and seen groups.
class _GroupLabel extends StatelessWidget {
  const _GroupLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Container(
        color: AppColors.scaffold,
        padding: const EdgeInsets.fromLTRB(
            AppSpacing.md, AppSpacing.sm, AppSpacing.md, AppSpacing.sm),
        child: Text(
          text.toUpperCase(),
          style: Theme.of(context)
              .textTheme
              .labelSmall
              ?.weight(FontWeight.w600)
              .copyWith(color: AppColors.textSecondary, letterSpacing: 0.8),
        ),
      );
}

/// Opens a notification's [route]: pages that cover the tabs (a driver's
/// job, a client's contract) are pushed so back returns here; tab pages
/// are gone to.
void openNotificationRoute(BuildContext context, String route) {
  final covers = RegExp(r'^/driver/jobs/[^/?]+').hasMatch(route) ||
      RegExp(r'^/client/orders/[^/?]+/contract').hasMatch(route);
  if (covers) {
    context.push(route);
  } else {
    context.go(route);
  }
}

/// The small amber "Action needed" label on important notifications.
class ActionNeededPill extends StatelessWidget {
  const ActionNeededPill({super.key});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.sm, vertical: 2),
        decoration: const BoxDecoration(
          color: AppColors.statusPastDue,
          borderRadius: AppRadius.pill,
        ),
        child: Text(
          'Action needed',
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: AppColors.onAccent, fontWeight: FontWeight.w600),
        ),
      );
}

/// Icon, icon colour and well colour for a notification of [type].
(IconData, Color, Color) notificationStyle(NotificationType type) =>
    switch (type) {
      NotificationType.jobCompleted ||
      NotificationType.bookingConfirmed ||
      NotificationType.unitsReceived ||
      NotificationType.suppliesDelivered ||
      NotificationType.pickupConfirmed ||
      NotificationType.deliveryCompleted ||
      NotificationType.invoicePaid ||
      NotificationType.paymentReceived ||
      NotificationType.contractSigned =>
        (
          Icons.check_circle_outline,
          AppColors.statusSuccess,
          AppColors.statusSuccessBg
        ),
      NotificationType.jobCancelled ||
      NotificationType.bookingDeclined ||
      NotificationType.invoiceOverdue =>
        (
          Icons.cancel_outlined,
          AppColors.statusError,
          AppColors.statusErrorBg
        ),
      NotificationType.issueReported ||
      NotificationType.jobRescheduled ||
      NotificationType.pickupChanged =>
        (
          Icons.report_problem_outlined,
          AppColors.statusWarning,
          AppColors.statusWarningBg
        ),
      NotificationType.contractToSign => (
          Icons.draw_outlined,
          AppColors.accentDeep,
          AppColors.skyTint
        ),
      NotificationType.jobReminder => (
          Icons.alarm_outlined,
          AppColors.accentDeep,
          AppColors.surfaceContainer
        ),
      NotificationType.jobReassigned => (
          Icons.swap_horiz,
          AppColors.textSecondary,
          AppColors.surfaceContainer
        ),
      NotificationType.invoiceReady => (
          Icons.receipt_long_outlined,
          AppColors.accentDeep,
          AppColors.surfaceContainer
        ),
      NotificationType.qrUnlinkedAlert => (
          Icons.qr_code_2,
          AppColors.accentDeep,
          AppColors.surfaceContainer
        ),
      NotificationType.directMessage => (
          Icons.chat_bubble_outline,
          AppColors.accentDeep,
          AppColors.surfaceContainer
        ),
      NotificationType.bookingReceived ||
      NotificationType.jobScheduled ||
      NotificationType.jobAssigned ||
      NotificationType.jobStarted ||
      NotificationType.driverEnRoute ||
      NotificationType.driverArrived ||
      NotificationType.deliveryRequested =>
        (
          Icons.local_shipping_outlined,
          AppColors.accentDeep,
          AppColors.surfaceContainer
        ),
      NotificationType.storageThreshold ||
      NotificationType.systemAlert =>
        (
          Icons.notifications_outlined,
          AppColors.textSecondary,
          AppColors.surfaceContainer
        ),
    };
