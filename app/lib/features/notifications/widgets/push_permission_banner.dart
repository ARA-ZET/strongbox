import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_radius.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../repositories/push_repository.dart';
import '../../../repositories/repository_providers.dart';
import '../providers/notification_providers.dart';

/// Getting notifications into the phone's notification bar:
///
/// - not asked yet → "Turn on notifications" (browsers only show their
///   prompt from a tap, so the website relies on this);
/// - the website on an iPhone → how to add it to the Home Screen, which
///   Safari requires before it allows notifications;
/// - blocked (Notifications page only) → where to turn them back on.
///
/// On the home screens ([onHome]) it can be put off with "Not now" until
/// the app is next opened. Renders nothing once notifications are on.
class PushPermissionBanner extends ConsumerWidget {
  const PushPermissionBanner({super.key, this.onHome = false});

  /// Shown on a home screen (dashboard, Jobs) rather than the
  /// Notifications page: offers "Not now" and skips the blocked notice.
  final bool onHome;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = ref.watch(pushNotificationsProvider).valueOrNull;
    if (onHome && ref.watch(pushPromptDismissedProvider)) {
      return const SizedBox.shrink();
    }
    final notNow = onHome
        ? TextButton(
            onPressed: () =>
                ref.read(pushPromptDismissedProvider.notifier).dismiss(),
            child: const Text('Not now'),
          )
        : null;

    if (status == PushPermission.notDetermined) {
      return _Prompt(
        icon: Icons.notifications_active_outlined,
        message: 'Get StrongBox notifications in your notification bar — '
            'even when the app is closed.',
        actions: [
          // ignore: use_null_aware_elements — build_runner can't parse `?x` yet.
          if (notNow != null) notNow,
          ElevatedButton(
            onPressed: () =>
                ref.read(pushNotificationsProvider.notifier).enable(),
            child: const Text('Turn on notifications'),
          ),
        ],
      );
    }
    if (status == PushPermission.unsupported &&
        ref.watch(systemNotificationRepositoryProvider).needsHomeScreenInstall) {
      return _Prompt(
        icon: Icons.add_to_home_screen_outlined,
        message: 'To get notifications on your iPhone, add StrongBox to your '
            'Home Screen: tap the Share button, then "Add to Home Screen", '
            'and open StrongBox from there.',
        // ignore: use_null_aware_elements — build_runner can't parse `?x` yet.
        actions: [if (notNow != null) notNow],
      );
    }
    if (status == PushPermission.denied && !onHome) {
      return const _Prompt(
        icon: Icons.notifications_off_outlined,
        message: 'Notifications are turned off for StrongBox on this device. '
            'Turn them on in your phone or browser settings to get them in '
            'the notification bar.',
        actions: [],
      );
    }
    return const SizedBox.shrink();
  }
}

class _Prompt extends StatelessWidget {
  const _Prompt({
    required this.icon,
    required this.message,
    required this.actions,
  });

  final IconData icon;
  final String message;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.md),
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.skyTint,
        borderRadius: AppRadius.md,
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: AppColors.accentDeep),
              const SizedBox(width: AppSpacing.sm),
              Expanded(child: Text(message, style: tt.bodyMedium)),
            ],
          ),
          if (actions.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              alignment: WrapAlignment.end,
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: actions,
            ),
          ],
        ],
      ),
    );
  }
}
