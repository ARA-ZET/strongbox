import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';

import '../core/constants/firestore_collections.dart';
import '../core/errors/app_exception.dart';
import '../core/models/price_notice.dart';

/// Price notices for items already in storage (functions/src/repricing.js).
///
/// A saved price list applies to new orders straight away. Items already
/// stored keep their price until an admin sends a notice; the server works
/// out each item's new price and the day it starts, writes the notices
/// and files and emails each one.
abstract class PriceNoticeRepository {
  /// What sending a notice now would change. Admin only.
  Future<PriceNoticeSummary> preview();

  /// Sends a notice to every client with items on older prices. Admin only.
  Future<PriceNoticeSummary> send();

  /// A client's notices, newest first.
  Stream<List<PriceNotice>> watchForClient(String tenantId, String clientId);
}

class FirebasePriceNoticeRepository implements PriceNoticeRepository {
  FirebasePriceNoticeRepository(this.db, this.functions);

  final FirebaseFirestore db;
  final FirebaseFunctions functions;

  @override
  Future<PriceNoticeSummary> preview() => _announce(send: false);

  @override
  Future<PriceNoticeSummary> send() => _announce(send: true);

  Future<PriceNoticeSummary> _announce({required bool send}) async {
    try {
      final result = await functions
          .httpsCallable(
            'announcePriceChange',
            options: HttpsCallableOptions(timeout: const Duration(minutes: 5)),
          )
          .call({'send': send});
      return PriceNoticeSummary.fromMap(
        Map<String, dynamic>.from(result.data as Map? ?? const {}),
      );
    } on FirebaseFunctionsException catch (error) {
      throw AppException(
        code: error.code,
        message: error.message ?? 'Could not reach the server. Try again.',
        original: error,
      );
    } catch (error) {
      throw AppException.from(error, 'Could not reach the server. Try again.');
    }
  }

  @override
  Stream<List<PriceNotice>> watchForClient(String tenantId, String clientId) =>
      db
          .collection(Collections.priceNotices)
          .where('tenantId', isEqualTo: tenantId)
          .where('clientId', isEqualTo: clientId)
          .where('isDeleted', isEqualTo: false)
          .snapshots()
          .map((snap) {
            final notices = snap.docs.map(PriceNotice.fromFirestore).toList()
              ..sort(
                (a, b) => (b.issuedAt ?? DateTime(0)).compareTo(
                  a.issuedAt ?? DateTime(0),
                ),
              );
            return notices;
          });
}
