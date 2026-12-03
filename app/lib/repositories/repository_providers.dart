import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show Ref;
import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'account_closure_repository.dart';
import 'audit_repository.dart';
import 'booking_repository.dart';
import 'client_repository.dart';
import 'document_repository.dart';
import 'driver_invite_repository.dart';
import 'item_repository.dart';
import 'issue_repository.dart';
import 'job_repository.dart';
import 'notification_repository.dart';
import 'photo_repository.dart';
import 'price_list_repository.dart';
import 'price_notice_repository.dart';
import 'push_repository.dart';
import 'system_notification_repository.dart';
import 'quote_draft_store.dart';
import 'qr_repository.dart';
import 'shift_repository.dart';
import 'storage_unit_repository.dart';
import 'subscription_repository.dart';
import 'tenant_repository.dart';
import 'user_repository.dart';
import 'vehicle_repository.dart';

part 'repository_providers.g.dart';

/// Raw Firebase handles — referenced only here and inside repositories.
@Riverpod(keepAlive: true)
FirebaseFirestore firestore(Ref ref) => FirebaseFirestore.instance;

@Riverpod(keepAlive: true)
FirebaseStorage firebaseStorage(Ref ref) => FirebaseStorage.instance;

/// Callables deploy to the default region, us-central1.
@Riverpod(keepAlive: true)
FirebaseFunctions firebaseFunctions(Ref ref) => FirebaseFunctions.instance;

@Riverpod(keepAlive: true)
StorageUnitRepository storageUnitRepository(Ref ref) =>
    FirestoreStorageUnitRepository(ref.watch(firestoreProvider));

@Riverpod(keepAlive: true)
JobRepository jobRepository(Ref ref) =>
    FirestoreJobRepository(ref.watch(firestoreProvider));

@Riverpod(keepAlive: true)
ClientRepository clientRepository(Ref ref) =>
    FirestoreClientRepository(ref.watch(firestoreProvider));

@Riverpod(keepAlive: true)
UserRepository userRepository(Ref ref) =>
    FirestoreUserRepository(ref.watch(firestoreProvider));

@Riverpod(keepAlive: true)
QRRepository qrRepository(Ref ref) =>
    FirestoreQRRepository(ref.watch(firestoreProvider));

@Riverpod(keepAlive: true)
PhotoRepository photoRepository(Ref ref) => FirestorePhotoRepository(
      ref.watch(firestoreProvider),
      ref.watch(firebaseStorageProvider),
    );

/// Notices of new prices for items already stored (announcePriceChange).
@Riverpod(keepAlive: true)
PriceNoticeRepository priceNoticeRepository(Ref ref) =>
    FirebasePriceNoticeRepository(
      ref.watch(firestoreProvider),
      ref.watch(firebaseFunctionsProvider),
    );

/// Invoice, receipt and contract PDFs filed by Cloud Functions.
@Riverpod(keepAlive: true)
DocumentRepository documentRepository(Ref ref) =>
    StorageDocumentRepository(ref.watch(firebaseStorageProvider));

@Riverpod(keepAlive: true)
AuditRepository auditRepository(Ref ref) =>
    FirestoreAuditRepository(ref.watch(firestoreProvider));

@Riverpod(keepAlive: true)
NotificationRepository notificationRepository(Ref ref) =>
    FirestoreNotificationRepository(ref.watch(firestoreProvider));

@Riverpod(keepAlive: true)
ShiftRepository shiftRepository(Ref ref) =>
    FirestoreShiftRepository(ref.watch(firestoreProvider));

@Riverpod(keepAlive: true)
IssueRepository issueRepository(Ref ref) =>
    FirestoreIssueRepository(ref.watch(firestoreProvider));

@Riverpod(keepAlive: true)
ItemRepository itemRepository(Ref ref) =>
    FirestoreItemRepository(ref.watch(firestoreProvider));

@Riverpod(keepAlive: true)
SubscriptionRepository subscriptionRepository(Ref ref) =>
    FirestoreSubscriptionRepository(
      ref.watch(firestoreProvider),
      ref.watch(firebaseFunctionsProvider),
    );

@Riverpod(keepAlive: true)
PriceListRepository priceListRepository(Ref ref) =>
    FirestorePriceListRepository(ref.watch(firestoreProvider));

@Riverpod(keepAlive: true)
TenantRepository tenantRepository(Ref ref) =>
    FirestoreTenantRepository(ref.watch(firestoreProvider));

@Riverpod(keepAlive: true)
PushRepository pushRepository(Ref ref) => FirebasePushRepository();

/// Pushes in the phone's notification bar while the app is open.
@Riverpod(keepAlive: true)
SystemNotificationRepository systemNotificationRepository(Ref ref) =>
    SystemNotificationRepository.forPlatform();

@Riverpod(keepAlive: true)
DriverInviteRepository driverInviteRepository(Ref ref) =>
    FunctionsDriverInviteRepository(
      ref.watch(firebaseFunctionsProvider),
      ref.watch(firestoreProvider),
    );

@Riverpod(keepAlive: true)
VehicleRepository vehicleRepository(Ref ref) =>
    FirestoreVehicleRepository(ref.watch(firestoreProvider));

@Riverpod(keepAlive: true)
BookingRepository bookingRepository(Ref ref) =>
    FunctionsBookingRepository(ref.watch(firebaseFunctionsProvider));

@Riverpod(keepAlive: true)
AccountClosureRepository accountClosureRepository(Ref ref) =>
    FunctionsAccountClosureRepository(ref.watch(firebaseFunctionsProvider));

@Riverpod(keepAlive: true)
QuoteDraftStore quoteDraftStore(Ref ref) => PrefsQuoteDraftStore();
