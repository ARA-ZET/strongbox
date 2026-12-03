// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'repository_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

String _$firestoreHash() => r'864285def6284159b44f9598dcde96347e0c1dce';

/// Raw Firebase handles — referenced only here and inside repositories.
///
/// Copied from [firestore].
@ProviderFor(firestore)
final firestoreProvider = Provider<FirebaseFirestore>.internal(
  firestore,
  name: r'firestoreProvider',
  debugGetCreateSourceHash:
      const bool.fromEnvironment('dart.vm.product') ? null : _$firestoreHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef FirestoreRef = ProviderRef<FirebaseFirestore>;
String _$firebaseStorageHash() => r'4d34fbbd82ac849c74805e19a05079afa5e20cad';

/// See also [firebaseStorage].
@ProviderFor(firebaseStorage)
final firebaseStorageProvider = Provider<FirebaseStorage>.internal(
  firebaseStorage,
  name: r'firebaseStorageProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$firebaseStorageHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef FirebaseStorageRef = ProviderRef<FirebaseStorage>;
String _$firebaseFunctionsHash() => r'd93861c0944a5de507eaed64d4c4ecf0b90ae818';

/// Callables deploy to the default region, us-central1.
///
/// Copied from [firebaseFunctions].
@ProviderFor(firebaseFunctions)
final firebaseFunctionsProvider = Provider<FirebaseFunctions>.internal(
  firebaseFunctions,
  name: r'firebaseFunctionsProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$firebaseFunctionsHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef FirebaseFunctionsRef = ProviderRef<FirebaseFunctions>;
String _$storageUnitRepositoryHash() =>
    r'dc5beed378f1f6c61ce71d94eb8f9073f13fbce4';

/// See also [storageUnitRepository].
@ProviderFor(storageUnitRepository)
final storageUnitRepositoryProvider = Provider<StorageUnitRepository>.internal(
  storageUnitRepository,
  name: r'storageUnitRepositoryProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$storageUnitRepositoryHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef StorageUnitRepositoryRef = ProviderRef<StorageUnitRepository>;
String _$jobRepositoryHash() => r'c65efa9885f7cccaed659f4f1ca4b081b9cc7cc2';

/// See also [jobRepository].
@ProviderFor(jobRepository)
final jobRepositoryProvider = Provider<JobRepository>.internal(
  jobRepository,
  name: r'jobRepositoryProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$jobRepositoryHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef JobRepositoryRef = ProviderRef<JobRepository>;
String _$clientRepositoryHash() => r'3158df0747df78ec614a693ec49792fedc1d2e3f';

/// See also [clientRepository].
@ProviderFor(clientRepository)
final clientRepositoryProvider = Provider<ClientRepository>.internal(
  clientRepository,
  name: r'clientRepositoryProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$clientRepositoryHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef ClientRepositoryRef = ProviderRef<ClientRepository>;
String _$userRepositoryHash() => r'5eb09d94753deef6e53f9358623faf8bc8263a6f';

/// See also [userRepository].
@ProviderFor(userRepository)
final userRepositoryProvider = Provider<UserRepository>.internal(
  userRepository,
  name: r'userRepositoryProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$userRepositoryHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef UserRepositoryRef = ProviderRef<UserRepository>;
String _$qrRepositoryHash() => r'99584b2eb898b1674c85a893fa2bd07129899977';

/// See also [qrRepository].
@ProviderFor(qrRepository)
final qrRepositoryProvider = Provider<QRRepository>.internal(
  qrRepository,
  name: r'qrRepositoryProvider',
  debugGetCreateSourceHash:
      const bool.fromEnvironment('dart.vm.product') ? null : _$qrRepositoryHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef QrRepositoryRef = ProviderRef<QRRepository>;
String _$photoRepositoryHash() => r'a959a94ef86dfb63627a47b460b1f1ff5652c7ab';

/// See also [photoRepository].
@ProviderFor(photoRepository)
final photoRepositoryProvider = Provider<PhotoRepository>.internal(
  photoRepository,
  name: r'photoRepositoryProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$photoRepositoryHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef PhotoRepositoryRef = ProviderRef<PhotoRepository>;
String _$priceNoticeRepositoryHash() =>
    r'e8c7ca484a58497e3ce6da249ba6dbb9c6d5a4f5';

/// Notices of new prices for items already stored (announcePriceChange).
///
/// Copied from [priceNoticeRepository].
@ProviderFor(priceNoticeRepository)
final priceNoticeRepositoryProvider = Provider<PriceNoticeRepository>.internal(
  priceNoticeRepository,
  name: r'priceNoticeRepositoryProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$priceNoticeRepositoryHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef PriceNoticeRepositoryRef = ProviderRef<PriceNoticeRepository>;
String _$documentRepositoryHash() =>
    r'f5dd24689a9101632970a3bf869813309188d43e';

/// Invoice, receipt and contract PDFs filed by Cloud Functions.
///
/// Copied from [documentRepository].
@ProviderFor(documentRepository)
final documentRepositoryProvider = Provider<DocumentRepository>.internal(
  documentRepository,
  name: r'documentRepositoryProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$documentRepositoryHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef DocumentRepositoryRef = ProviderRef<DocumentRepository>;
String _$auditRepositoryHash() => r'6fdb4e8f8bbeb90d7fdfddcda870f07b708d7a0b';

/// See also [auditRepository].
@ProviderFor(auditRepository)
final auditRepositoryProvider = Provider<AuditRepository>.internal(
  auditRepository,
  name: r'auditRepositoryProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$auditRepositoryHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef AuditRepositoryRef = ProviderRef<AuditRepository>;
String _$notificationRepositoryHash() =>
    r'ff427218a7cee2c85aa345ca5c544cd808de05cf';

/// See also [notificationRepository].
@ProviderFor(notificationRepository)
final notificationRepositoryProvider =
    Provider<NotificationRepository>.internal(
  notificationRepository,
  name: r'notificationRepositoryProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$notificationRepositoryHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef NotificationRepositoryRef = ProviderRef<NotificationRepository>;
String _$shiftRepositoryHash() => r'a0555f564993bc734906a4c7434d76dc56b656bb';

/// See also [shiftRepository].
@ProviderFor(shiftRepository)
final shiftRepositoryProvider = Provider<ShiftRepository>.internal(
  shiftRepository,
  name: r'shiftRepositoryProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$shiftRepositoryHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef ShiftRepositoryRef = ProviderRef<ShiftRepository>;
String _$issueRepositoryHash() => r'd94a4ac73c8386c4a3ad2f164c90972209d9fa4f';

/// See also [issueRepository].
@ProviderFor(issueRepository)
final issueRepositoryProvider = Provider<IssueRepository>.internal(
  issueRepository,
  name: r'issueRepositoryProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$issueRepositoryHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef IssueRepositoryRef = ProviderRef<IssueRepository>;
String _$itemRepositoryHash() => r'639afa506e0c4433946f0b25ff904c7ed8d96d61';

/// See also [itemRepository].
@ProviderFor(itemRepository)
final itemRepositoryProvider = Provider<ItemRepository>.internal(
  itemRepository,
  name: r'itemRepositoryProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$itemRepositoryHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef ItemRepositoryRef = ProviderRef<ItemRepository>;
String _$subscriptionRepositoryHash() =>
    r'abe5a11e5139fb95d333736ee47bc40edf139a9b';

/// See also [subscriptionRepository].
@ProviderFor(subscriptionRepository)
final subscriptionRepositoryProvider =
    Provider<SubscriptionRepository>.internal(
  subscriptionRepository,
  name: r'subscriptionRepositoryProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$subscriptionRepositoryHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef SubscriptionRepositoryRef = ProviderRef<SubscriptionRepository>;
String _$priceListRepositoryHash() =>
    r'30f14dcd832341231fe961eead7eb67dc4de8a10';

/// See also [priceListRepository].
@ProviderFor(priceListRepository)
final priceListRepositoryProvider = Provider<PriceListRepository>.internal(
  priceListRepository,
  name: r'priceListRepositoryProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$priceListRepositoryHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef PriceListRepositoryRef = ProviderRef<PriceListRepository>;
String _$tenantRepositoryHash() => r'de718ac9e864d3a2413cbefdb83c5736aea4bdb4';

/// See also [tenantRepository].
@ProviderFor(tenantRepository)
final tenantRepositoryProvider = Provider<TenantRepository>.internal(
  tenantRepository,
  name: r'tenantRepositoryProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$tenantRepositoryHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef TenantRepositoryRef = ProviderRef<TenantRepository>;
String _$pushRepositoryHash() => r'72c518849358991d084e0c950164f2cd7035fffc';

/// See also [pushRepository].
@ProviderFor(pushRepository)
final pushRepositoryProvider = Provider<PushRepository>.internal(
  pushRepository,
  name: r'pushRepositoryProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$pushRepositoryHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef PushRepositoryRef = ProviderRef<PushRepository>;
String _$systemNotificationRepositoryHash() =>
    r'63e608f7210a98149f560e0035b42ea9b9b67922';

/// Pushes in the phone's notification bar while the app is open.
///
/// Copied from [systemNotificationRepository].
@ProviderFor(systemNotificationRepository)
final systemNotificationRepositoryProvider =
    Provider<SystemNotificationRepository>.internal(
  systemNotificationRepository,
  name: r'systemNotificationRepositoryProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$systemNotificationRepositoryHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef SystemNotificationRepositoryRef
    = ProviderRef<SystemNotificationRepository>;
String _$driverInviteRepositoryHash() =>
    r'791f6d6bc891f3597460c8612669b933c37f7eb9';

/// See also [driverInviteRepository].
@ProviderFor(driverInviteRepository)
final driverInviteRepositoryProvider =
    Provider<DriverInviteRepository>.internal(
  driverInviteRepository,
  name: r'driverInviteRepositoryProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$driverInviteRepositoryHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef DriverInviteRepositoryRef = ProviderRef<DriverInviteRepository>;
String _$vehicleRepositoryHash() => r'86e6f9db68e89c9e10774ac9b996fcd04d8d2c5e';

/// See also [vehicleRepository].
@ProviderFor(vehicleRepository)
final vehicleRepositoryProvider = Provider<VehicleRepository>.internal(
  vehicleRepository,
  name: r'vehicleRepositoryProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$vehicleRepositoryHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef VehicleRepositoryRef = ProviderRef<VehicleRepository>;
String _$bookingRepositoryHash() => r'97cf477e2e3ce7d5f917c362f6df05c3b1fb05cd';

/// See also [bookingRepository].
@ProviderFor(bookingRepository)
final bookingRepositoryProvider = Provider<BookingRepository>.internal(
  bookingRepository,
  name: r'bookingRepositoryProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$bookingRepositoryHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef BookingRepositoryRef = ProviderRef<BookingRepository>;
String _$accountClosureRepositoryHash() =>
    r'991efe930ee091ea199234d01d62a844375d605f';

/// See also [accountClosureRepository].
@ProviderFor(accountClosureRepository)
final accountClosureRepositoryProvider =
    Provider<AccountClosureRepository>.internal(
  accountClosureRepository,
  name: r'accountClosureRepositoryProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$accountClosureRepositoryHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef AccountClosureRepositoryRef = ProviderRef<AccountClosureRepository>;
String _$quoteDraftStoreHash() => r'cc978437b9e3fc0c8d62e99313206a5641d540fa';

/// See also [quoteDraftStore].
@ProviderFor(quoteDraftStore)
final quoteDraftStoreProvider = Provider<QuoteDraftStore>.internal(
  quoteDraftStore,
  name: r'quoteDraftStoreProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$quoteDraftStoreHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef QuoteDraftStoreRef = ProviderRef<QuoteDraftStore>;
// ignore_for_file: type=lint
// ignore_for_file: subtype_of_sealed_class, invalid_use_of_internal_member, invalid_use_of_visible_for_testing_member
