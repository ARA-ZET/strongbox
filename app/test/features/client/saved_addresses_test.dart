import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:strong_box/core/models/client.dart';
import 'package:strong_box/core/models/value_objects.dart';
import 'package:strong_box/features/auth/providers/auth_provider.dart';
import 'package:strong_box/features/client/providers/client_providers.dart';
import 'package:strong_box/repositories/repository_providers.dart';

class _FakeUser implements User {
  @override
  String get uid => 'client-user';

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

const _home = Address(line1: '12 Long St', city: 'Cape Town');
const _work = Address(line1: '1 Dock Rd', city: 'Cape Town', postCode: '8001');

void main() {
  test('a client from before saved addresses has their one, as Home', () {
    const client = Client(id: 'c', tenantId: 't', address: _home);
    expect(client.savedAddresses.single.label, 'Home');
    expect(client.isDefault(client.savedAddresses.single), isTrue);
    expect(const Client(id: 'c', tenantId: 't').savedAddresses, isEmpty);
  });

  test('the default comes first; places match ignoring case and spaces', () {
    const client = Client(
      id: 'c',
      tenantId: 't',
      address: _work,
      addresses: [
        SavedAddress(id: 'a', label: 'Home', address: _home),
        SavedAddress(id: 'b', label: 'Work', address: _work),
      ],
    );
    expect(client.savedAddresses.map((a) => a.id), ['b', 'a']);
    expect(
      const Address(
        line1: ' 1 dock rd',
        city: 'CAPE TOWN',
        postCode: '8001',
      ).samePlace(_work),
      isTrue,
    );
    expect(_work.oneLine, '1 Dock Rd, Cape Town, 8001');
    expect(const Address(line1: '1 Dock Rd').isComplete, isFalse);
  });

  group('saving addresses', () {
    late FakeFirebaseFirestore db;
    late ProviderContainer container;

    setUp(() async {
      db = FakeFirebaseFirestore();
      await db.collection('clients').doc('client-1').set({
        'tenantId': 'strongbox-default',
        'primaryUserId': 'client-user',
        'displayName': 'Thandi Nkosi',
        'address': _home.toJson(),
        'isDeleted': false,
      });
      container = ProviderContainer(
        overrides: [
          firestoreProvider.overrideWithValue(db),
          authStateProvider.overrideWith((ref) => Stream.value(_FakeUser())),
          currentActorIdProvider.overrideWithValue('client-user'),
          currentUserIdProvider.overrideWithValue('client-user'),
        ],
      );
      addTearDown(container.dispose);
      final sub = container.listen(currentClientProvider, (_, _) {});
      addTearDown(sub.close);
      await container.read(currentClientProvider.future);
    });

    AccountActions actions() => container.read(accountActionsProvider.notifier);

    Future<Client> stored() async {
      // Let the client stream catch up with the write.
      await Future<void>.delayed(Duration.zero);
      final doc = await db.collection('clients').doc('client-1').get();
      return Client.fromFirestore(doc);
    }

    test('a new address joins the one they had; the default stays', () async {
      await actions().saveAddress(
        const SavedAddress(id: 'w', label: 'Work', address: _work),
      );
      final client = await stored();
      expect(client.addresses.map((a) => a.label), ['Home', 'Work']);
      expect(client.address, _home);

      // The same place again isn't added twice.
      await actions().saveAddress(
        const SavedAddress(id: 'x', label: 'Other', address: _work),
      );
      expect((await stored()).addresses, hasLength(2));
    });

    test('making one the default, then removing it', () async {
      await actions().saveAddress(
        const SavedAddress(id: 'w', label: 'Work', address: _work),
        makeDefault: true,
      );
      expect((await stored()).address, _work);

      await actions().removeAddress('w');
      final client = await stored();
      expect(client.addresses.map((a) => a.label), ['Home']);
      expect(client.address, _home); // the next one is the default

      await actions().setDefaultAddress('home');
      await actions().removeAddress('home');
      expect((await stored()).address, const Address());
    });

    test('editing one keeps it the default when it was', () async {
      const moved = Address(line1: '14 Long St', city: 'Cape Town');
      await actions().saveAddress(
        const SavedAddress(id: 'home', label: 'Home', address: moved),
      );
      final client = await stored();
      expect(client.addresses.single.address, moved);
      expect(client.address, moved);
    });

    test('there is room for ten', () async {
      for (var i = 0; i < 9; i++) {
        await actions().saveAddress(
          SavedAddress(
            id: '$i',
            address: Address(line1: '$i Main Rd', city: 'Durban'),
          ),
        );
      }
      expect((await stored()).addresses, hasLength(10));
      await expectLater(
        actions().saveAddress(
          const SavedAddress(
            id: 'more',
            address: Address(line1: '99 Main Rd', city: 'Durban'),
          ),
        ),
        throwsA(isA<StateError>()),
      );
    });
  });
}
