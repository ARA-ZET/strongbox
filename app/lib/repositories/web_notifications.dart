// The browser half of SystemNotificationRepository (web builds only — the
// stub stands in elsewhere).
import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:flutter/foundation.dart';
import 'package:web/web.dart' as web;

/// Where the Firebase JS SDK registers web/firebase-messaging-sw.js. That
/// worker shows background pushes and, for the ones shown from here,
/// handles the tap (its `notificationclick` listener).
const _fcmScope = '/firebase-cloud-messaging-push-scope';

/// What the worker posts back when one of these is tapped.
const _openMessage = 'strongbox:open';

final _taps = StreamController<String>.broadcast();
bool _listening = false;

/// Whether the page can show notifications at all, and they're allowed.
bool get _permitted =>
    globalContext.has('Notification') &&
    web.Notification.permission == 'granted';

/// Starts listening for taps relayed by the service worker.
void listen() {
  if (_listening) return;
  _listening = true;
  try {
    if (!web.window.navigator.has('serviceWorker')) return;
    final container = web.window.navigator.serviceWorker;
    container.addEventListener(
      'message',
      ((web.MessageEvent event) {
        final data = event.data?.dartify();
        if (data is Map &&
            data['type'] == _openMessage &&
            data['route'] is String) {
          _taps.add(data['route'] as String);
        }
      }).toJS,
    );
    // Messages wait until this is called when listening with
    // addEventListener rather than `onmessage`.
    container.startMessages();
  } catch (error) {
    debugPrint('Notification taps unavailable: $error');
  }
}

/// Puts a notification in the system tray through the push service worker.
/// False when it can't (no permission, no worker yet, unsupported browser).
Future<bool> show({
  required String tag,
  required String title,
  required String body,
  required String? route,
  required bool important,
}) async {
  try {
    if (!_permitted || !web.window.navigator.has('serviceWorker')) {
      return false;
    }
    final registration = await web.window.navigator.serviceWorker
        .getRegistration(_fcmScope)
        .toDart;
    if (registration == null) return false;
    await registration
        .showNotification(
          title,
          web.NotificationOptions(
            body: body,
            tag: tag,
            icon: '/icons/Icon-192.png',
            badge: '/icons/badge-96.png',
            requireInteraction: important,
            data: {'strongboxRoute': route}.jsify(),
          ),
        )
        .toDart;
    return true;
  } catch (error) {
    debugPrint('Notification not shown: $error');
    return false;
  }
}

/// Routes of notifications tapped while the app is open.
Stream<String> get taps => _taps.stream;

/// Whether the site is running as an installed (Home Screen) app — Safari
/// on iPhone only allows web push there.
bool get standalone {
  try {
    if (web.window.matchMedia('(display-mode: standalone)').matches) {
      return true;
    }
    return web.window.navigator['standalone']?.dartify() == true;
  } catch (_) {
    return false;
  }
}
