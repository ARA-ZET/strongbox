import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/models/app_notification.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_radius.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/relative_time.dart';
import '../providers/notification_providers.dart';
import 'notification_inbox.dart';

/// "Action needed" notifications pinned at the top of a portal's home
/// screen — a contract to sign, an overdue invoice, a new job, a booking to
/// confirm — so they can't be missed in the inbox. Each opens where it
/// leads (and is marked read) or is dismissed. Renders nothing when there
/// are none, and carries its own bottom gap.
class ImportantAlerts extends ConsumerWidget {
  const ImportantAlerts({
    super.key,
    required this.inboxRoute,
    this.max = 3,
    this.shownElsewhere = const {},
  });

  /// Where "See all" goes — the role's notifications page.
  final String inboxRoute;

  /// How many cards to show before "See all".
  final int max;

  /// Routes the screen already puts in front of the user (the client's
  /// To do card): an alert leading to one of them isn't repeated here.
  final Set<String> shownElsewhere;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final alerts = ref
        .watch(importantNotificationsProvider)
        .where((alert) => !shownElsewhere.contains(alert.route))
        .toList();
    if (alerts.isEmpty) return const SizedBox.shrink();
    final tt = Theme.of(context).textTheme;

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final alert in alerts.take(max)) ...[
            _AlertCard(alert: alert),
            const SizedBox(height: AppSpacing.sm),
          ],
          if (alerts.length > max)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: () => context.push(inboxRoute),
                child: Text('See all ${alerts.length} that need you',
                    style: tt.labelLarge
                        ?.copyWith(color: AppColors.accentDeep)),
              ),
            ),
        ],
      ),
    );
  }
}

class _AlertCard extends ConsumerWidget {
  const _AlertCard({required this.alert});

  final AppNotification alert;

  void _markRead(WidgetRef ref) => ref
      .read(notificationActionsProvider.notifier)
      .markRead(alert)
      .catchError((_) {});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tt = Theme.of(context).textTheme;
    final (icon, fg, bg) = notificationStyle(alert.type);
    final route = alert.route;
    final canOpen = route != null && route.startsWith('/');

    return Container(
      decoration: BoxDecoration(
        color: AppColors.statusPastDueBg,
        borderRadius: AppRadius.md,
        border: Border.all(
            color: AppColors.statusPastDue.withValues(alpha: 0.35)),
      ),
      child: ClipRRect(
        borderRadius: AppRadius.md,
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(width: 5, color: AppColors.statusPastDue),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(AppSpacing.sm + 4,
                      AppSpacing.sm + 4, AppSpacing.sm, AppSpacing.xs),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                                color: bg, shape: BoxShape.circle),
                            child: Icon(icon, size: 20, color: fg),
                          ),
                          const SizedBox(width: AppSpacing.sm + 4),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  [
                                    'ACTION NEEDED',
                                    if (alert.createdAt != null)
                                      relativeTime(alert.createdAt!)
                                          .toUpperCase(),
                                  ].join(' · '),
                                  style: tt.labelSmall?.copyWith(
                                      color: AppColors.statusPastDue,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: 0.5),
                                ),
                                const SizedBox(height: 2),
                                Text(alert.title,
                                    style: tt.titleMedium,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis),
                                if (alert.body.isNotEmpty) ...[
                                  const SizedBox(height: 2),
                                  Text(alert.body,
                                      style: tt.bodySmall?.copyWith(
                                          color: AppColors.textSecondary),
                                      maxLines: 3,
                                      overflow: TextOverflow.ellipsis),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          TextButton(
                            style: TextButton.styleFrom(
                              minimumSize: const Size(0, 44),
                              foregroundColor: AppColors.textSecondary,
                            ),
                            onPressed: () => _markRead(ref),
                            child: const Text('Dismiss'),
                          ),
                          if (canOpen) ...[
                            const SizedBox(width: AppSpacing.xs),
                            TextButton(
                              style: TextButton.styleFrom(
                                minimumSize: const Size(0, 44),
                                foregroundColor: AppColors.accentDeep,
                              ),
                              onPressed: () {
                                _markRead(ref);
                                openNotificationRoute(context, route);
                              },
                              child: Text('Open',
                                  style: tt.labelLarge?.copyWith(
                                      color: AppColors.accentDeep,
                                      fontWeight: FontWeight.w700)),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
