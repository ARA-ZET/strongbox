import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show Ref;
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../core/enums/app_enums.dart';
import '../../../core/models/app_notification.dart';
import '../../../core/providers/tenant_provider.dart';
import '../../../core/utils/async_value_ext.dart';
import '../../../repositories/push_repository.dart';
import '../../../repositories/repository_providers.dart';
import '../../auth/providers/auth_provider.dart';

part 'notification_providers.g.dart';

/// The current user's notifications, newest first (doc 22). Written by
/// Cloud Functions on job and billing events, and by admins' messages.
@riverpod
Stream<List<AppNotification>> myNotifications(Ref ref) {
  final uid = ref.watch(currentUserIdProvider);
  if (uid == null) return Stream.value(const []);
  final tenantId = ref.watch(currentTenantIdProvider);
  return ref
      .watch(notificationRepositoryProvider)
      .watchForUser(tenantId, uid);
}

/// Unread alerts addressed to every admin (`userId == null`) — only for
/// admins; everyone else gets an empty list.
@riverpod
Stream<List<AppNotification>> adminBroadcasts(Ref ref) {
  final role = ref.watch(currentUserProvider).valueOrNull?.role;
  if (role != UserRole.admin) return Stream.value(const []);
  return ref
      .watch(notificationRepositoryProvider)
      .watchAdminAlerts(ref.watch(currentTenantIdProvider));
}

/// Unread "Action needed" notifications, newest first — pinned at the top
/// of each portal's home screen ([ImportantAlerts]) and turning the bell
/// red. Admins also see the high-priority alerts sent to all admins.
@riverpod
List<AppNotification> importantNotifications(Ref ref) {
  final mine = ref.watch(myNotificationsProvider).valueOrNull ?? const [];
  final shared = ref.watch(adminBroadcastsProvider).valueOrNull ?? const [];
  return [...mine, ...shared]
      .where((n) => n.isImportant && !n.isRead && !n.isDeleted)
      .toList()
    ..sort((a, b) => (b.createdAt ?? DateTime(0))
        .compareTo(a.createdAt ?? DateTime(0)));
}

/// Unread count for the bell badge.
@riverpod
int unreadNotificationCount(Ref ref) =>
    (ref.watch(myNotificationsProvider).valueOrNull ?? const [])
        .where((n) => !n.isRead)
        .length;

/// Mark-read actions for the inbox.
@Riverpod(keepAlive: true)
class NotificationActions extends _$NotificationActions {
  @override
  FutureOr<void> build() {}

  /// Marks [notification] read (no-op when it already is).
  Future<void> markRead(AppNotification notification) async {
    if (notification.isRead) return;
    state = await AsyncValue.guard(() => ref
        .read(notificationRepositoryProvider)
        .markRead(notification.id));
    state.throwIfError();
  }

  /// Marks all of the current user's notifications read.
  Future<void> markAllRead() async {
    final uid = ref.read(currentUserIdProvider);
    if (uid == null) return;
    state = const AsyncLoading();
    state = await AsyncValue.guard(() => ref
        .read(notificationRepositoryProvider)
        .markAllRead(ref.read(currentTenantIdProvider), uid));
    state.throwIfError();
  }
}

/// "Not now" on the turn-on-notifications prompt: hides it on the home
/// screens until the app is next opened (the Notifications page still
/// offers it).
@Riverpod(keepAlive: true)
class PushPromptDismissed extends _$PushPromptDismissed {
  @override
  bool build() => false;

  void dismiss() => state = true;
}

/// Registers this device for push while someone is signed in (doc 22).
///
/// Phones ask for permission at sign-in. Browsers only prompt reliably from
/// a click, so on web [PushPermissionBanner] calls [enable] instead.
@Riverpod(keepAlive: true)
class PushNotifications extends _$PushNotifications {
  StreamSubscription<String>? _refresh;
  String? _uid;
  String? _token;

  @override
  Future<PushPermission> build() async {
    final uid =
        ref.watch(authStateProvider.select((auth) => auth.valueOrNull?.uid));
    ref.onDispose(() => _refresh?.cancel());
    _uid = uid;
    _token = null;
    if (uid == null) return PushPermission.unsupported;

    final push = ref.watch(pushRepositoryProvider);
    var status = await push.permission();
    if (status == PushPermission.notDetermined && !kIsWeb) {
      status = await push.requestPermission();
    }
    if (status == PushPermission.granted) await _register(uid);
    return status;
  }

  /// Asks for permission (call from a tap) and registers when granted.
  Future<void> enable() async {
    final uid = _uid;
    if (uid == null) return;
    final status = await ref.read(pushRepositoryProvider).requestPermission();
    if (status == PushPermission.granted) await _register(uid);
    state = AsyncData(status);
  }

  /// Picks up notifications turned on in the phone's or browser's settings
  /// (what the Notifications page tells someone who refused to do) when
  /// the app comes back to the front. Never prompts: only a refusal from
  /// this session is looked at again, so the prompt's own pause and resume
  /// can't loop.
  Future<void> recheck() async {
    final uid = _uid;
    if (uid == null || state.valueOrNull != PushPermission.denied) return;
    final status = await ref.read(pushRepositoryProvider).permission();
    if (status != PushPermission.granted || _uid != uid) return;
    await _register(uid);
    state = const AsyncData(PushPermission.granted);
  }

  /// Forgets this device's token so the next person to sign in here does
  /// not receive the previous user's pushes. Never throws.
  Future<void> unregister() async {
    final uid = _uid;
    final token = _token;
    await _refresh?.cancel();
    _refresh = null;
    if (uid == null || token == null) return;
    try {
      await ref.read(userRepositoryProvider).removeFcmToken(uid, token);
    } catch (error) {
      debugPrint('Could not remove push token: $error');
    }
  }

  Future<void> _register(String uid) async {
    final push = ref.read(pushRepositoryProvider);
    final users = ref.read(userRepositoryProvider);

    Future<void> save(String token) async {
      _token = token;
      try {
        await users.addFcmToken(uid, token);
      } catch (error) {
        debugPrint('Could not save push token: $error');
      }
    }

    final token = await push.token();
    if (token != null) await save(token);
    await _refresh?.cancel();
    _refresh = push.onTokenRefresh.listen(save);
  }
}
