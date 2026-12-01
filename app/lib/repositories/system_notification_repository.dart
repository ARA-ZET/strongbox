import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../core/constants/notification_channels.dart';
import '../core/theme/app_colors.dart';
import 'push_repository.dart';
import 'web_notifications_stub.dart'
    if (dart.library.js_interop) 'web_notifications.dart'
    as browser;

/// Notifications in the phone's notification bar (the system tray) while
/// the app is open.
///
/// When the app is closed or in the background, FCM puts a push there by
/// itself — the Android status-bar icon and channel come from the push
/// (functions/src/push.js), the browser's from the service worker. When the
/// app is open, FCM hands the push to the app instead (onForegroundMessage)
/// and this shows it, so every notification lands in the notification bar
/// either way.
abstract class SystemNotificationRepository {
  /// The platform's implementation: Android, the browser, or none.
  factory SystemNotificationRepository.forPlatform() {
    if (kIsWeb) return WebSystemNotifications();
    if (defaultTargetPlatform == TargetPlatform.android) {
      return AndroidSystemNotifications();
    }
    return const NoSystemNotifications();
  }

  /// Gets ready to show and to report taps: on Android, creates the
  /// "Action needed" and "Updates" channels (so background pushes find
  /// them too). Safe to call more than once.
  Future<void> init();

  /// Shows [message] in the notification bar. False when it can't — no
  /// permission, unsupported — so the caller can show it in the app.
  Future<bool> show(PushMessage message);

  /// The route of a notification shown by [show] that the user tapped.
  Stream<String> get onTap;

  /// The route of a notification shown by [show] whose tap launched the
  /// app, if any.
  Future<String?> launchRoute();

  /// The website on an iPhone, not yet added to the Home Screen: Safari
  /// only allows notifications once it is (PushPermissionBanner says how).
  bool get needsHomeScreenInstall;
}

/// iOS and desktop: the app shows pushes itself while it's open.
class NoSystemNotifications implements SystemNotificationRepository {
  const NoSystemNotifications();

  @override
  Future<void> init() async {}

  @override
  Future<bool> show(PushMessage message) async => false;

  @override
  Stream<String> get onTap => const Stream.empty();

  @override
  Future<String?> launchRoute() async => null;

  @override
  bool get needsHomeScreenInstall => false;
}

/// Android, through flutter_local_notifications: the same channels, icon
/// and accent colour as a push shown by FCM.
class AndroidSystemNotifications implements SystemNotificationRepository {
  AndroidSystemNotifications([FlutterLocalNotificationsPlugin? plugin])
    : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _plugin;
  final _taps = StreamController<String>.broadcast();
  Future<bool>? _ready;

  /// The generated status-bar icon (packages/brand/build.mjs).
  static const _icon = 'ic_notification';

  AndroidFlutterLocalNotificationsPlugin? get _android => _plugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();

  @override
  Future<void> init() => _initialised();

  Future<bool> _initialised() => _ready ??= () async {
    try {
      await _plugin.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings(_icon),
        ),
        onDidReceiveNotificationResponse: (response) {
          final route = response.payload;
          if (route != null && route.startsWith('/')) _taps.add(route);
        },
      );
      for (final channel in NotificationChannels.all) {
        await _android?.createNotificationChannel(
          AndroidNotificationChannel(
            channel.id,
            channel.name,
            description: channel.description,
            importance: channel.important
                ? Importance.high
                : Importance.defaultImportance,
          ),
        );
      }
      return true;
    } catch (error) {
      debugPrint('Notification bar unavailable: $error');
      return false;
    }
  }();

  @override
  Future<bool> show(PushMessage message) async {
    if (!await _initialised()) return false;
    try {
      if (await _android?.areNotificationsEnabled() == false) return false;
      final channel = NotificationChannels.forPush(
        important: message.important,
      );
      await _plugin.show(
        id:
            (message.id ?? '${message.title}${DateTime.now()}').hashCode &
            0x7fffffff,
        title: message.title,
        body: message.body,
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            channel.id,
            channel.name,
            channelDescription: channel.description,
            icon: _icon,
            color: AppColors.accent,
            importance: channel.important
                ? Importance.high
                : Importance.defaultImportance,
            priority: channel.important
                ? Priority.high
                : Priority.defaultPriority,
            // The whole message when pulled down, not one cut-off line.
            styleInformation: BigTextStyleInformation(message.body),
          ),
        ),
        payload: message.route,
      );
      return true;
    } catch (error) {
      debugPrint('Notification not shown: $error');
      return false;
    }
  }

  @override
  Stream<String> get onTap => _taps.stream;

  @override
  Future<String?> launchRoute() async {
    if (!await _initialised()) return null;
    try {
      final details = await _plugin.getNotificationAppLaunchDetails();
      if (details == null || !details.didNotificationLaunchApp) return null;
      final route = details.notificationResponse?.payload;
      return route != null && route.startsWith('/') ? route : null;
    } catch (_) {
      return null;
    }
  }

  @override
  bool get needsHomeScreenInstall => false;
}

/// The browser: shown through the push service worker
/// (web/firebase-messaging-sw.js), which also handles the tap — it focuses
/// the app and posts the route back, or opens the app at that route.
class WebSystemNotifications implements SystemNotificationRepository {
  @override
  Future<void> init() async => browser.listen();

  @override
  Future<bool> show(PushMessage message) => browser.show(
    tag: message.id ?? message.title,
    title: message.title,
    body: message.body,
    route: message.route,
    important: message.important,
  );

  @override
  Stream<String> get onTap => browser.taps;

  /// A tap with the app closed opens it at the notification's route, so
  /// the router is already there.
  @override
  Future<String?> launchRoute() async => null;

  @override
  bool get needsHomeScreenInstall =>
      defaultTargetPlatform == TargetPlatform.iOS && !browser.standalone;
}
