// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'notification_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

String _$myNotificationsHash() => r'a573054e2044eeed599cc156037df62400e2b721';

/// The current user's notifications, newest first (doc 22). Written by
/// Cloud Functions on job and billing events, and by admins' messages.
///
/// Copied from [myNotifications].
@ProviderFor(myNotifications)
final myNotificationsProvider =
    AutoDisposeStreamProvider<List<AppNotification>>.internal(
  myNotifications,
  name: r'myNotificationsProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$myNotificationsHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef MyNotificationsRef
    = AutoDisposeStreamProviderRef<List<AppNotification>>;
String _$adminBroadcastsHash() => r'c422fe8522f66c53592760ed12aaf88313ae86a2';

/// Unread alerts addressed to every admin (`userId == null`) — only for
/// admins; everyone else gets an empty list.
///
/// Copied from [adminBroadcasts].
@ProviderFor(adminBroadcasts)
final adminBroadcastsProvider =
    AutoDisposeStreamProvider<List<AppNotification>>.internal(
  adminBroadcasts,
  name: r'adminBroadcastsProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$adminBroadcastsHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef AdminBroadcastsRef
    = AutoDisposeStreamProviderRef<List<AppNotification>>;
String _$importantNotificationsHash() =>
    r'163e450d4bc61b2d9162c30c2f536a4e7fc835ea';

/// Unread "Action needed" notifications, newest first — pinned at the top
/// of each portal's home screen ([ImportantAlerts]) and turning the bell
/// red. Admins also see the high-priority alerts sent to all admins.
///
/// Copied from [importantNotifications].
@ProviderFor(importantNotifications)
final importantNotificationsProvider =
    AutoDisposeProvider<List<AppNotification>>.internal(
  importantNotifications,
  name: r'importantNotificationsProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$importantNotificationsHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef ImportantNotificationsRef
    = AutoDisposeProviderRef<List<AppNotification>>;
String _$unreadNotificationCountHash() =>
    r'9fda74d18b226751cd998c1f3a8cc997607ce974';

/// Unread count for the bell badge.
///
/// Copied from [unreadNotificationCount].
@ProviderFor(unreadNotificationCount)
final unreadNotificationCountProvider = AutoDisposeProvider<int>.internal(
  unreadNotificationCount,
  name: r'unreadNotificationCountProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$unreadNotificationCountHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef UnreadNotificationCountRef = AutoDisposeProviderRef<int>;
String _$notificationActionsHash() =>
    r'203499bd51663c022eefa96957f3669cd40dd85a';

/// Mark-read actions for the inbox.
///
/// Copied from [NotificationActions].
@ProviderFor(NotificationActions)
final notificationActionsProvider =
    AsyncNotifierProvider<NotificationActions, void>.internal(
  NotificationActions.new,
  name: r'notificationActionsProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$notificationActionsHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef _$NotificationActions = AsyncNotifier<void>;
String _$pushPromptDismissedHash() =>
    r'29eaeca4e96e3106814080d2b17b3de9869e7267';

/// "Not now" on the turn-on-notifications prompt: hides it on the home
/// screens until the app is next opened (the Notifications page still
/// offers it).
///
/// Copied from [PushPromptDismissed].
@ProviderFor(PushPromptDismissed)
final pushPromptDismissedProvider =
    NotifierProvider<PushPromptDismissed, bool>.internal(
  PushPromptDismissed.new,
  name: r'pushPromptDismissedProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$pushPromptDismissedHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef _$PushPromptDismissed = Notifier<bool>;
String _$pushNotificationsHash() => r'3c5a9cd004689a8b1922aed73a4b41b5ad90a0ed';

/// Registers this device for push while someone is signed in (doc 22).
///
/// Phones ask for permission at sign-in. Browsers only prompt reliably from
/// a click, so on web [PushPermissionBanner] calls [enable] instead.
///
/// Copied from [PushNotifications].
@ProviderFor(PushNotifications)
final pushNotificationsProvider =
    AsyncNotifierProvider<PushNotifications, PushPermission>.internal(
  PushNotifications.new,
  name: r'pushNotificationsProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$pushNotificationsHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef _$PushNotifications = AsyncNotifier<PushPermission>;
// ignore_for_file: type=lint
// ignore_for_file: subtype_of_sealed_class, invalid_use_of_internal_member, invalid_use_of_visible_for_testing_member
