import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../repositories/push_repository.dart';
import '../../../repositories/repository_providers.dart';
import '../../../repositories/system_notification_repository.dart';
import '../../../routing/app_router.dart';
import '../providers/notification_providers.dart';

/// Sits above every screen (MaterialApp.builder): keeps push registration
/// alive, puts pushes that arrive while the app is open in the phone's
/// notification bar (as when it's closed), and opens the route of a
/// notification the user tapped.
///
/// "Action needed" pushes also get an in-app banner that stays until it's
/// opened or dismissed. Where the notification bar isn't available (no
/// permission, iOS, desktop), a routine push shows as a snackbar instead.
class PushListener extends ConsumerStatefulWidget {
  const PushListener({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<PushListener> createState() => _PushListenerState();
}

class _PushListenerState extends ConsumerState<PushListener> {
  final _subscriptions = <StreamSubscription<Object>>[];
  late final SystemNotificationRepository _system;
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    final push = ref.read(pushRepositoryProvider);
    _system = ref.read(systemNotificationRepositoryProvider);
    // Back from the phone's settings with notifications now on: register
    // this device straight away, not at the next launch.
    _lifecycle = AppLifecycleListener(
        onResume: () => ref.read(pushNotificationsProvider.notifier).recheck());
    // Channels exist before the first push, foreground or background.
    _system.init();
    _subscriptions
      ..add(push.onForegroundMessage.listen(_show))
      ..add(push.onMessageOpened.listen(_open))
      ..add(_system.onTap.listen(_go));
    push.initialMessage().then((message) {
      if (message != null) _open(message);
    });
    _system.launchRoute().then((route) {
      if (route != null) _go(route);
    });
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    for (final subscription in _subscriptions) {
      subscription.cancel();
    }
    super.dispose();
  }

  void _open(PushMessage message) => _go(message.route);

  void _go(String? route) {
    if (!mounted || route == null || !route.startsWith('/')) return;
    ref.read(appRouterProvider).go(route);
  }

  Future<void> _show(PushMessage message) async {
    if (!mounted || message.title.isEmpty) return;
    final inTray = await _system.show(message);
    if (!mounted) return;
    if (message.important) return _showBanner(message);
    if (!inTray) _showSnackBar(message);
  }

  void _showSnackBar(PushMessage message) {
    final tt = Theme.of(context).textTheme;
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      SnackBar(
        duration: const Duration(seconds: 6),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(message.title,
                style: tt.bodyMedium?.copyWith(
                    color: Colors.white, fontWeight: FontWeight.w600)),
            if (message.body.isNotEmpty)
              Text(message.body,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: tt.bodySmall?.copyWith(color: Colors.white70)),
          ],
        ),
        action: message.route == null
            ? null
            : SnackBarAction(label: 'View', onPressed: () => _open(message)),
      ),
    );
  }

  /// An "Action needed" push stays on screen until it is opened or
  /// dismissed — a snackbar would be gone before the driver looks up.
  void _showBanner(PushMessage message) {
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;
    final tt = Theme.of(context).textTheme;
    messenger
      ..clearMaterialBanners()
      ..showMaterialBanner(MaterialBanner(
        backgroundColor: AppColors.statusPastDueBg,
        leading: const Icon(Icons.notifications_active,
            color: AppColors.statusPastDue),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(message.title,
                style: tt.titleSmall?.copyWith(color: AppColors.textPrimary)),
            if (message.body.isNotEmpty)
              Text(message.body,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: tt.bodySmall
                      ?.copyWith(color: AppColors.textSecondary)),
          ],
        ),
        actions: [
          TextButton(
            onPressed: messenger.hideCurrentMaterialBanner,
            child: const Text('Dismiss'),
          ),
          if (message.route != null)
            TextButton(
              onPressed: () {
                messenger.hideCurrentMaterialBanner();
                _open(message);
              },
              child: const Text('View'),
            ),
        ],
      ));
  }

  @override
  Widget build(BuildContext context) {
    // Registers this device's token while someone is signed in.
    ref.watch(pushNotificationsProvider);
    return widget.child;
  }
}
