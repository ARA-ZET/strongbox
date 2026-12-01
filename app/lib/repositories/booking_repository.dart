import 'dart:convert';
import 'dart:typed_data';

import 'package:cloud_functions/cloud_functions.dart';

import '../core/enums/app_enums.dart';
import '../core/errors/app_exception.dart';
import '../core/models/quote.dart';
import '../core/models/value_objects.dart';

/// A booked pickup: the new job (awaiting confirmation), its paired supply
/// drop-off when supplies come first, and its "awaiting pickup" units.
typedef BookedPickup = ({
  String jobId,
  String? supplyJobId,
  int unitCount,
  int monthlyZar,
  int pickupZar,
  int onceOffZar,
});

/// An item that is not on the price list, by the size given (the client's
/// own item) or measured at pickup.
typedef MeasuredItem = ({
  String label,
  int lengthCm,
  int widthCm,
  int heightCm,
});

/// What a pickup comes to after a change.
typedef AmendedPickup = ({int unitCount, int monthlyZar});

/// When supplies are delivered ahead of the pickup (journey Path A).
typedef SupplyDropSlot = ({DateTime date, TimeWindow timeWindow});

/// Client-side bookings, via Cloud Functions so every price, unit and date
/// is checked server-side:
/// - `bookPickup` prices every item from the live price list and creates
///   the pickup (plus a supply drop-off for Path A) and one storage unit per
///   item in one write.
/// - `requestDelivery` checks the units are the client's and in storage,
///   then creates the delivery job and moves them to pending delivery.
/// Both arrive `pendingConfirmation` for an admin to confirm.
/// - `cancelOrder` cancels the client's pickup or delivery until the
///   driver starts it, releasing its units.
/// - `amendPickup` adds, removes or re-sizes a pickup's items before the
///   client signs — the client until the driver arrives, the driver at the
///   door. Prices are set server-side.
abstract class BookingRepository {
  /// Changes [jobId]'s items: [boxes] / [loose] are counts to add per
  /// price-list id, [measured] items priced by size, [removeUnitIds] come
  /// off, [resize] maps a unit id to its new price-list id, and [remeasure]
  /// maps a unit id to the length, width and height (cm) the driver
  /// measured (driver or admin only).
  Future<AmendedPickup> amendPickup(
    String jobId, {
    Map<String, int> boxes = const {},
    Map<String, int> loose = const {},
    List<MeasuredItem> measured = const [],
    List<String> removeUnitIds = const [],
    Map<String, String> resize = const {},
    Map<String, (int, int, int)> remeasure = const {},
  });

  Future<BookedPickup> bookPickup({
    required QuoteDraft quote,
    required String vehicleId,
    required DateTime date,
    required TimeWindow timeWindow,
    required Address address,
    String? notes,
    String? accessNotes,
    SupplyDropSlot? suppliesFirst,
  });

  /// Returns the new delivery job's id.
  Future<String> requestDelivery({
    required List<String> unitIds,
    required DateTime date,
    required TimeWindow timeWindow,
    required Address address,
    String? notes,
  });

  /// Cancels the client's own order before the driver starts it. A
  /// supplies-first pickup's drop-off is cancelled with it.
  Future<void> cancelOrder(String jobId, {String? reason});

  /// The client signs their pickup's storage contract on their own phone,
  /// after the driver sent it there (`signContract` function). [png] is the
  /// signature; [name] who signed.
  Future<void> signContract(String jobId, Uint8List png, {String? name});
}

class FunctionsBookingRepository implements BookingRepository {
  FunctionsBookingRepository(this.functions);

  final FirebaseFunctions functions;

  @override
  Future<BookedPickup> bookPickup({
    required QuoteDraft quote,
    required String vehicleId,
    required DateTime date,
    required TimeWindow timeWindow,
    required Address address,
    String? notes,
    String? accessNotes,
    SupplyDropSlot? suppliesFirst,
  }) async {
    try {
      final result = await functions.httpsCallable('bookPickup').call({
        'boxes': quote.boxes,
        'loose': quote.loose,
        if (quote.custom.isNotEmpty)
          'custom': [
            for (final item in quote.custom)
              {
                'label': item.label,
                'lengthCm': item.lengthCm,
                'widthCm': item.widthCm,
                'heightCm': item.heightCm,
                'count': item.quantity,
              },
          ],
        'vehicle': vehicleId,
        'supplies': quote.supplies,
        'helperHours': quote.helperHours,
        // The chosen calendar day at local midnight, with its offset.
        'date': _day(date),
        'timeWindow': timeWindow.name,
        'address': _address(address),
        if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
        if (accessNotes != null && accessNotes.trim().isNotEmpty)
          'accessNotes': accessNotes.trim(),
        if (suppliesFirst != null) ...{
          'suppliesFirst': true,
          'supplyDate': _day(suppliesFirst.date),
          'supplyWindow': suppliesFirst.timeWindow.name,
        },
      });
      final data = Map<String, dynamic>.from(result.data as Map);
      return (
        jobId: data['jobId'] as String,
        supplyJobId: data['supplyJobId'] as String?,
        unitCount: (data['unitIds'] as List).length,
        monthlyZar: (data['monthlyZar'] as num).toInt(),
        pickupZar: (data['pickupZar'] as num).toInt(),
        onceOffZar: (data['onceOffZar'] as num? ?? 0).toInt(),
      );
    } on FirebaseFunctionsException catch (error) {
      throw AppException(
        code: error.code,
        message: error.message ?? 'Could not book the pickup. Try again.',
        original: error,
      );
    } catch (error) {
      throw AppException.from(error, 'Could not book the pickup. Try again.');
    }
  }

  @override
  Future<AmendedPickup> amendPickup(
    String jobId, {
    Map<String, int> boxes = const {},
    Map<String, int> loose = const {},
    List<MeasuredItem> measured = const [],
    List<String> removeUnitIds = const [],
    Map<String, String> resize = const {},
    Map<String, (int, int, int)> remeasure = const {},
  }) async {
    const fallback = 'Could not update the pickup. Try again.';
    try {
      final result = await functions.httpsCallable('amendPickup').call({
        'jobId': jobId,
        'add': {
          'boxes': boxes,
          'loose': loose,
          'measured': [
            for (final item in measured)
              {
                'label': item.label,
                'lengthCm': item.lengthCm,
                'widthCm': item.widthCm,
                'heightCm': item.heightCm,
              },
          ],
        },
        'remove': removeUnitIds,
        'resize': [
          for (final entry in resize.entries)
            {'unitId': entry.key, 'priceKey': entry.value},
        ],
        if (remeasure.isNotEmpty)
          'remeasure': [
            for (final MapEntry(key: unitId, value: (l, w, h))
                in remeasure.entries)
              {'unitId': unitId, 'lengthCm': l, 'widthCm': w, 'heightCm': h},
          ],
      });
      final data = Map<String, dynamic>.from(result.data as Map);
      return (
        unitCount: (data['unitCount'] as num).toInt(),
        monthlyZar: (data['monthlyZar'] as num).toInt(),
      );
    } on FirebaseFunctionsException catch (error) {
      throw AppException(
        code: error.code,
        message: error.message ?? fallback,
        original: error,
      );
    } catch (error) {
      throw AppException.from(error, fallback);
    }
  }

  @override
  Future<String> requestDelivery({
    required List<String> unitIds,
    required DateTime date,
    required TimeWindow timeWindow,
    required Address address,
    String? notes,
  }) async {
    try {
      final result = await functions.httpsCallable('requestDelivery').call({
        'unitIds': unitIds,
        'date': _day(date),
        'timeWindow': timeWindow.name,
        'address': _address(address),
        if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
      });
      return Map<String, dynamic>.from(result.data as Map)['jobId'] as String;
    } on FirebaseFunctionsException catch (error) {
      throw AppException(
        code: error.code,
        message: error.message ?? 'Could not request the delivery. Try again.',
        original: error,
      );
    } catch (error) {
      throw AppException.from(
          error, 'Could not request the delivery. Try again.');
    }
  }

  @override
  Future<void> cancelOrder(String jobId, {String? reason}) async {
    try {
      await functions.httpsCallable('cancelOrder').call({
        'jobId': jobId,
        if (reason != null && reason.trim().isNotEmpty) 'reason': reason.trim(),
      });
    } on FirebaseFunctionsException catch (error) {
      throw AppException(
        code: error.code,
        message: error.message ?? 'Could not cancel the order. Try again.',
        original: error,
      );
    } catch (error) {
      throw AppException.from(error, 'Could not cancel the order. Try again.');
    }
  }

  @override
  Future<void> signContract(String jobId, Uint8List png,
      {String? name}) async {
    try {
      await functions.httpsCallable('signContract').call({
        'jobId': jobId,
        'signaturePng': base64Encode(png),
        if (name != null && name.trim().isNotEmpty) 'name': name.trim(),
      });
    } on FirebaseFunctionsException catch (error) {
      throw AppException(
        code: error.code,
        message: error.message ?? 'Could not sign the contract. Try again.',
        original: error,
      );
    } catch (error) {
      throw AppException.from(error, 'Could not sign the contract. Try again.');
    }
  }

  static Map<String, dynamic> _address(Address address) => {
        'line1': address.line1,
        'line2': address.line2,
        'city': address.city,
        'postCode': address.postCode,
      };

  static String _day(DateTime date) =>
      _isoWithOffset(DateTime(date.year, date.month, date.day));

  static String _isoWithOffset(DateTime local) {
    final offset = local.timeZoneOffset;
    final sign = offset.isNegative ? '-' : '+';
    final hours = offset.inHours.abs().toString().padLeft(2, '0');
    final minutes = (offset.inMinutes.abs() % 60).toString().padLeft(2, '0');
    final base = local.toIso8601String().split('.').first;
    return '$base$sign$hours:$minutes';
  }
}
