import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart' show AuthorizationStatus;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:strong_box/core/enums/app_enums.dart';
import 'package:strong_box/core/models/app_notification.dart';
import 'package:strong_box/core/models/audit_event.dart';
import 'package:strong_box/features/auth/providers/auth_provider.dart';
import 'package:strong_box/features/notifications/providers/notification_providers.dart';
import 'package:strong_box/features/notifications/widgets/important_alerts.dart';
import 'package:strong_box/features/notifications/widgets/notification_inbox.dart';
import 'package:strong_box/features/notifications/widgets/push_listener.dart';
import 'package:strong_box/features/notifications/widgets/push_permission_banner.dart';
import 'package:strong_box/repositories/notification_repository.dart';
import 'package:strong_box/repositories/push_repository.dart';
import 'package:strong_box/repositories/repository_providers.dart';
import 'package:strong_box/repositories/system_notification_repository.dart';
import 'package:strong_box/repositories/user_repository.dart';
import 'package:strong_box/routing/app_router.dart';

class _FakeUser implements User {
  _FakeUser(this.uid);

  @override
  final String uid;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeNotificationRepository implements NotificationRepository {
  _FakeNotificationRepository(this.items);

  final List<AppNotification> items;
  final read = <String>[];
  var allRead = 0;

  @override
  Stream<List<AppNotification>> watchForUser(String tenantId, String userId) =>
      Stream.value(items);

  @override
  Future<void> markRead(String notificationId) async =>
      read.add(notificationId);

  @override
  Future<void> markAllRead(String tenantId, String userId) async => allRead++;

  @override
  Stream<List<AppNotification>> watchAdminAlerts(String tenantId) =>
      Stream.value(const []);

  @override
  Stream<List<AuditEvent>> watchFeed(String tenantId, {int limit = 50}) =>
      Stream.value(const []);

  @override
  Future<void> create({
    required String tenantId,
    required NotificationType type,
    required String title,
    required String body,
    String? userId,
    String? entityType,
    String? entityId,
  }) async {}
}

class _FakePushRepository implements PushRepository {
  _FakePushRepository(this.status);

  PushPermission status;
  final refresh = StreamController<String>.broadcast();
  final foreground = StreamController<PushMessage>.broadcast();
  var prompts = 0;

  @override
  Future<PushPermission> permission() async => status;

  @override
  Future<PushPermission> requestPermission() async {
    prompts++;
    return status = PushPermission.granted;
  }

  @override
  Future<String?> token() async => 'token-1';

  @override
  Stream<String> get onTokenRefresh => refresh.stream;

  @override
  Stream<PushMessage> get onForegroundMessage => foreground.stream;

  @override
  Stream<PushMessage> get onMessageOpened => const Stream.empty();

  @override
  Future<PushMessage?> initialMessage() async => null;
}

/// The phone's notification bar: records what it showed; [available]
/// false = no permission / not supported.
class _FakeSystemNotifications implements SystemNotificationRepository {
  _FakeSystemNotifications({
    this.available = true,
    this.launch,
    this.needsHomeScreenInstall = false,
  });

  final bool available;
  final String? launch;
  @override
  final bool needsHomeScreenInstall;
  final shown = <PushMessage>[];
  final taps = StreamController<String>.broadcast();
  var inits = 0;

  @override
  Future<void> init() async => inits++;

  @override
  Future<bool> show(PushMessage message) async {
    if (!available) return false;
    shown.add(message);
    return true;
  }

  @override
  Stream<String> get onTap => taps.stream;

  @override
  Future<String?> launchRoute() async => launch;
}

/// Push registration with a fixed answer to "may we notify you?".
class _StubPushNotifications extends PushNotifications {
  _StubPushNotifications(this.status);

  final PushPermission status;
  var enabled = 0;

  @override
  Future<PushPermission> build() async => status;

  @override
  Future<void> enable() async => enabled++;
}

class _FakeUserRepository implements UserRepository {
  final tokens = <String>{};

  @override
  Future<void> addFcmToken(String uid, String token) async => tokens.add(token);

  @override
  Future<void> removeFcmToken(String uid, String token) async =>
      tokens.remove(token);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

AppNotification _n(String id,
        {bool read = false,
        String? route,
        String title = 'Title',
        bool important = false}) =>
    AppNotification(
      id: id,
      tenantId: 'strongbox-default',
      type: NotificationType.jobAssigned,
      priority: important
          ? NotificationPriority.high
          : NotificationPriority.normal,
      title: title,
      body: 'Body',
      userId: 'driver-1',
      route: route,
      isRead: read,
      createdAt: DateTime.now(),
    );

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  test('a notification type this build does not know still parses', () {
    final n = AppNotification.fromJson({
      'id': 'n1',
      'tenantId': 'strongbox-default',
      'type': 'somethingNewer',
      'title': 'Hi',
      'route': '/driver/jobs/j1',
    });
    expect(n.type, NotificationType.systemAlert);
    expect(n.route, '/driver/jobs/j1');
    expect(n.priority, NotificationPriority.normal);
    expect(n.isImportant, isFalse);
  });

  test('priority parses, and an unknown one reads as normal', () {
    AppNotification parse(String priority) => AppNotification.fromJson({
          'id': 'n1',
          'tenantId': 'strongbox-default',
          'type': 'contractToSign',
          'priority': priority,
        });
    expect(parse('high').isImportant, isTrue);
    expect(parse('high').type, NotificationType.contractToSign);
    expect(parse('urgent!').priority, NotificationPriority.normal);
  });

  group('NotificationInbox', () {
    late _FakeNotificationRepository repo;

    Future<void> pump(WidgetTester tester) async {
      final router = GoRouter(routes: [
        GoRoute(
          path: '/',
          builder: (_, _) =>
              const Scaffold(body: SingleChildScrollView(child: NotificationInbox())),
        ),
        GoRoute(
          path: '/driver/jobs/:id',
          builder: (_, state) =>
              Text('job ${state.pathParameters['id']}'),
        ),
      ]);
      await tester.pumpWidget(ProviderScope(
        overrides: [
          notificationRepositoryProvider.overrideWithValue(repo),
          authStateProvider
              .overrideWith((ref) => Stream.value(_FakeUser('driver-1'))),
          currentActorIdProvider.overrideWithValue('driver-1'),
          currentUserIdProvider.overrideWithValue('driver-1'),
        ],
        child: MaterialApp.router(routerConfig: router),
      ));
      await tester.pumpAndSettle();
    }

    testWidgets('counts unread and marks all read', (tester) async {
      repo = _FakeNotificationRepository(
          [_n('a'), _n('b'), _n('c', read: true)]);
      await pump(tester);
      expect(find.text('2 unread'), findsOneWidget);
      await tester.tap(find.text('Mark all read'));
      await tester.pump();
      expect(repo.allRead, 1);
    });

    testWidgets('tapping marks read and opens the route', (tester) async {
      repo = _FakeNotificationRepository(
          [_n('a', route: '/driver/jobs/j1', title: 'New pickup assigned')]);
      await pump(tester);
      await tester.tap(find.text('New pickup assigned'));
      await tester.pumpAndSettle();
      expect(repo.read, ['a']);
      expect(find.text('job j1'), findsOneWidget);
    });

    testWidgets('action-needed rows come first, labelled', (tester) async {
      repo = _FakeNotificationRepository([
        _n('a', title: 'Newest, routine'),
        _n('b', title: 'Sign your contract', important: true),
        _n('c', title: 'Old and done', important: true, read: true),
      ]);
      await pump(tester);
      expect(find.text('Action needed'), findsOneWidget);
      final urgent = tester.getTopLeft(find.text('Sign your contract')).dy;
      final routine = tester.getTopLeft(find.text('Newest, routine')).dy;
      expect(urgent, lessThan(routine));
    });

    testWidgets('unseen sit under New, seen under Earlier', (tester) async {
      repo = _FakeNotificationRepository([
        _n('a', read: true, title: 'Old news'),
        _n('b', title: 'Fresh'),
      ]);
      await pump(tester);
      final newAt = tester.getTopLeft(find.text('NEW')).dy;
      final earlierAt = tester.getTopLeft(find.text('EARLIER')).dy;
      expect(tester.getTopLeft(find.text('Fresh')).dy,
          inExclusiveRange(newAt, earlierAt));
      expect(tester.getTopLeft(find.text('Old news')).dy,
          greaterThan(earlierAt));
    });

    testWidgets('no group labels when everything is unread', (tester) async {
      repo = _FakeNotificationRepository([_n('a'), _n('b')]);
      await pump(tester);
      expect(find.text('NEW'), findsNothing);
      expect(find.text('EARLIER'), findsNothing);
    });

    testWidgets('empty inbox explains what will appear', (tester) async {
      repo = _FakeNotificationRepository(const []);
      await pump(tester);
      expect(find.text('All caught up'), findsOneWidget);
      expect(find.text('No notifications yet'), findsOneWidget);
    });
  });

  group('ImportantAlerts', () {
    late _FakeNotificationRepository repo;

    Future<void> pump(WidgetTester tester,
        {Set<String> shownElsewhere = const {}}) async {
      final router = GoRouter(routes: [
        GoRoute(
          path: '/',
          builder: (_, _) => Scaffold(
              body: SingleChildScrollView(
                  child: ImportantAlerts(
                      inboxRoute: '/inbox', shownElsewhere: shownElsewhere))),
        ),
        GoRoute(
          path: '/driver/jobs/:id',
          builder: (_, state) =>
              Text('job ${state.pathParameters['id']}'),
        ),
        GoRoute(path: '/inbox', builder: (_, _) => const Text('inbox')),
      ]);
      await tester.pumpWidget(ProviderScope(
        overrides: [
          notificationRepositoryProvider.overrideWithValue(repo),
          authStateProvider
              .overrideWith((ref) => Stream.value(_FakeUser('driver-1'))),
          currentActorIdProvider.overrideWithValue('driver-1'),
          currentUserIdProvider.overrideWithValue('driver-1'),
        ],
        child: MaterialApp.router(routerConfig: router),
      ));
      await tester.pumpAndSettle();
    }

    testWidgets('pins only unread action-needed ones; dismiss marks read',
        (tester) async {
      repo = _FakeNotificationRepository([
        _n('a', title: 'New pickup assigned', important: true),
        _n('b', title: 'Routine update'),
        _n('c', title: 'Seen already', important: true, read: true),
      ]);
      await pump(tester);
      expect(find.text('New pickup assigned'), findsOneWidget);
      expect(find.text('Routine update'), findsNothing);
      expect(find.text('Seen already'), findsNothing);
      await tester.tap(find.text('Dismiss'));
      await tester.pump();
      expect(repo.read, ['a']);
    });

    testWidgets('open marks read and pushes the job', (tester) async {
      repo = _FakeNotificationRepository([
        _n('a',
            title: 'Pickup moved',
            important: true,
            route: '/driver/jobs/j9'),
      ]);
      await pump(tester);
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      expect(repo.read, ['a']);
      expect(find.text('job j9'), findsOneWidget);
    });

    testWidgets('one the screen already shows (a To do) is not repeated',
        (tester) async {
      repo = _FakeNotificationRepository([
        _n('a',
            title: 'Sign your storage contract',
            important: true,
            route: '/client/orders/j1/contract'),
        _n('b', title: 'Invoice overdue', important: true, route: '/billing'),
      ]);
      await pump(tester, shownElsewhere: {'/client/orders/j1/contract'});
      expect(find.text('Sign your storage contract'), findsNothing);
      expect(find.text('Invoice overdue'), findsOneWidget);
    });

    testWidgets('nothing important: nothing shown', (tester) async {
      repo = _FakeNotificationRepository([_n('a')]);
      await pump(tester);
      expect(find.byType(Container), findsNothing);
    });
  });

  group('PushListener — pushes while the app is open', () {
    late _FakePushRepository push;

    PushMessage message({bool important = false}) => (
          id: 'n1',
          title: important ? 'Please sign your storage contract' : 'On the way',
          body: 'Sipho is coming',
          route: '/client/orders/j1',
          important: important,
        );

    Future<void> pump(WidgetTester tester,
        _FakeSystemNotifications system) async {
      push = _FakePushRepository(PushPermission.granted);
      final router = GoRouter(routes: [
        GoRoute(
            path: '/',
            builder: (_, _) => const Scaffold(body: Text('home'))),
        GoRoute(
          path: '/client/orders/:id',
          builder: (_, state) =>
              Scaffold(body: Text('order ${state.pathParameters['id']}')),
        ),
      ]);
      await tester.pumpWidget(ProviderScope(
        overrides: [
          pushRepositoryProvider.overrideWithValue(push),
          systemNotificationRepositoryProvider.overrideWithValue(system),
          userRepositoryProvider.overrideWithValue(_FakeUserRepository()),
          appRouterProvider.overrideWithValue(router),
          authStateProvider.overrideWith((ref) => Stream.value(null)),
        ],
        child: MaterialApp.router(
          routerConfig: router,
          builder: (context, child) => PushListener(child: child!),
        ),
      ));
      await tester.pumpAndSettle();
    }

    testWidgets('go to the notification bar, not a snackbar', (tester) async {
      final system = _FakeSystemNotifications();
      await pump(tester, system);
      expect(system.inits, 1); // channels made before the first push
      push.foreground.add(message());
      await tester.pumpAndSettle();
      expect(system.shown.single.id, 'n1');
      expect(find.byType(SnackBar), findsNothing);
    });

    testWidgets('action needed: the notification bar and the in-app banner',
        (tester) async {
      final system = _FakeSystemNotifications();
      await pump(tester, system);
      push.foreground.add(message(important: true));
      await tester.pumpAndSettle();
      expect(system.shown.single.important, isTrue);
      expect(find.byType(MaterialBanner), findsOneWidget);
      expect(find.text('Please sign your storage contract'), findsOneWidget);
    });

    testWidgets('no notification bar (permission off): a snackbar instead',
        (tester) async {
      await pump(tester, _FakeSystemNotifications(available: false));
      push.foreground.add(message());
      await tester.pump();
      await tester.pump();
      expect(find.byType(SnackBar), findsOneWidget);
      expect(find.text('On the way'), findsOneWidget);
    });

    testWidgets('a tap in the notification bar opens its page',
        (tester) async {
      final system = _FakeSystemNotifications();
      await pump(tester, system);
      system.taps.add('/client/orders/j1');
      await tester.pumpAndSettle();
      expect(find.text('order j1'), findsOneWidget);
    });

    testWidgets('one tapped while the app was closed opens its page',
        (tester) async {
      await pump(
          tester, _FakeSystemNotifications(launch: '/client/orders/j2'));
      expect(find.text('order j2'), findsOneWidget);
    });
  });

  group('PushPermissionBanner — getting into the notification bar', () {
    late _StubPushNotifications registration;

    Future<void> pump(
      WidgetTester tester,
      PushPermission status, {
      bool onHome = true,
      bool iPhoneWebsite = false,
    }) async {
      registration = _StubPushNotifications(status);
      await tester.pumpWidget(ProviderScope(
        overrides: [
          pushNotificationsProvider.overrideWith(() => registration),
          systemNotificationRepositoryProvider.overrideWithValue(
              _FakeSystemNotifications(
                  needsHomeScreenInstall: iPhoneWebsite)),
        ],
        child: MaterialApp(
          home: Scaffold(body: PushPermissionBanner(onHome: onHome)),
        ),
      ));
      await tester.pumpAndSettle();
    }

    testWidgets('not asked yet: turn on, or put off with Not now',
        (tester) async {
      await pump(tester, PushPermission.notDetermined);
      await tester.tap(find.text('Turn on notifications'));
      expect(registration.enabled, 1);
      await tester.tap(find.text('Not now'));
      await tester.pump();
      expect(find.text('Turn on notifications'), findsNothing);
    });

    testWidgets('the website on an iPhone: add it to the Home Screen first',
        (tester) async {
      await pump(tester, PushPermission.unsupported, iPhoneWebsite: true);
      expect(find.textContaining('Add to Home Screen'), findsOneWidget);
      await pump(tester, PushPermission.unsupported);
      expect(find.byType(Container), findsNothing);
    });

    testWidgets('blocked: said on the Notifications page, not on home',
        (tester) async {
      await pump(tester, PushPermission.denied, onHome: false);
      expect(find.textContaining('turned off for StrongBox'), findsOneWidget);
      expect(find.text('Not now'), findsNothing);
      await pump(tester, PushPermission.denied);
      expect(find.byType(Container), findsNothing);
    });

    testWidgets('on: nothing', (tester) async {
      await pump(tester, PushPermission.granted);
      expect(find.byType(Container), findsNothing);
    });
  });

  group('FirebasePushRepository.statusFor', () {
    // firebase_messaging on Android only ever reports authorized or denied.
    test('Android: "denied" means not granted yet, so the app may ask', () {
      expect(
          FirebasePushRepository.statusFor(AuthorizationStatus.denied,
              android: true),
          PushPermission.notDetermined);
      expect(
          FirebasePushRepository.statusFor(AuthorizationStatus.authorized,
              android: true),
          PushPermission.granted);
    });

    test('browsers and iPhones say what they mean', () {
      expect(
          FirebasePushRepository.statusFor(AuthorizationStatus.denied,
              android: false),
          PushPermission.denied);
      expect(
          FirebasePushRepository.statusFor(AuthorizationStatus.notDetermined,
              android: false),
          PushPermission.notDetermined);
      expect(
          FirebasePushRepository.statusFor(AuthorizationStatus.provisional,
              android: false),
          PushPermission.granted);
    });
  });

  group('PushNotifications', () {
    late _FakePushRepository push;
    late _FakeUserRepository users;
    late StreamController<User?> auth;
    late ProviderContainer container;

    setUp(() {
      users = _FakeUserRepository();
      auth = StreamController<User?>.broadcast();
    });
    tearDown(() {
      container.dispose();
      auth.close();
    });

    ProviderContainer make(PushPermission status) {
      push = _FakePushRepository(status);
      return container = ProviderContainer(overrides: [
        pushRepositoryProvider.overrideWithValue(push),
        userRepositoryProvider.overrideWithValue(users),
        authStateProvider.overrideWith((ref) => auth.stream),
      ]);
    }

    Future<PushPermission> signIn(String uid) async {
      final sub = container.listen(pushNotificationsProvider, (_, _) {});
      addTearDown(sub.close);
      auth.add(_FakeUser(uid));
      await Future<void>.delayed(Duration.zero);
      return container.read(pushNotificationsProvider.future);
    }

    test('saves the device token once permission is granted', () async {
      make(PushPermission.granted);
      expect(await signIn('u1'), PushPermission.granted);
      expect(users.tokens, {'token-1'});

      push.refresh.add('token-2');
      await Future<void>.delayed(Duration.zero);
      expect(users.tokens, {'token-1', 'token-2'});
    });

    test('phones ask for permission at sign-in', () async {
      make(PushPermission.notDetermined);
      expect(await signIn('u1'), PushPermission.granted);
      expect(push.prompts, 1);
      expect(users.tokens, {'token-1'});
    });

    test('a refused device is left alone', () async {
      make(PushPermission.denied);
      expect(await signIn('u1'), PushPermission.denied);
      expect(users.tokens, isEmpty);
    });

    test('turned on in the phone settings: registered on return to the app',
        () async {
      make(PushPermission.denied);
      expect(await signIn('u1'), PushPermission.denied);
      final notifier = container.read(pushNotificationsProvider.notifier);

      await notifier.recheck(); // back, still off: nothing, and no prompt
      expect(users.tokens, isEmpty);
      expect(push.prompts, 0);

      push.status = PushPermission.granted; // switched on in Settings
      await notifier.recheck();
      expect(users.tokens, {'token-1'});
      expect(container.read(pushNotificationsProvider).valueOrNull,
          PushPermission.granted);
      expect(push.prompts, 0);
    });

    test('signing out forgets this device', () async {
      make(PushPermission.granted);
      await signIn('u1');
      await container.read(pushNotificationsProvider.notifier).unregister();
      expect(users.tokens, isEmpty);
    });
  });
}
