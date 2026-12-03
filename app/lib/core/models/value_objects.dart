import 'package:freezed_annotation/freezed_annotation.dart';

part 'value_objects.freezed.dart';
part 'value_objects.g.dart';

/// Embedded postal address (doc 03).
@freezed
class Address with _$Address {
  const factory Address({
    @Default('') String line1,
    String? line2,
    @Default('') String city,
    String? state,
    @Default('') String postCode,
    @Default('ZA') String country,
    double? lat,
    double? lng,
  }) = _Address;

  factory Address.fromJson(Map<String, dynamic> json) =>
      _$AddressFromJson(json);
}

/// One of a client's saved addresses: a name for it ("Home", "Work") and
/// the address. Kept on the client record (`addresses`, at most
/// [SavedAddressX.max]) and cleared when the account closes.
@freezed
class SavedAddress with _$SavedAddress {
  const factory SavedAddress({
    required String id,
    @Default('') String label,
    @Default(Address()) Address address,
  }) = _SavedAddress;

  factory SavedAddress.fromJson(Map<String, dynamic> json) =>
      _$SavedAddressFromJson(json);
}

extension SavedAddressX on SavedAddress {
  /// Most a client can save (firestore.rules).
  static const max = 10;
}

extension AddressX on Address {
  /// Street and suburb/city are needed to find it.
  bool get isComplete => line1.trim().isNotEmpty && city.trim().isNotEmpty;

  /// "12 Long St, Unit 4, Cape Town, 8001".
  String get oneLine => [line1, line2 ?? '', city, postCode]
      .map((part) => part.trim())
      .where((part) => part.isNotEmpty)
      .join(', ');

  /// The same place, ignoring spacing and case.
  bool samePlace(Address other) {
    String key(Address a) => [a.line1, a.line2 ?? '', a.city, a.postCode]
        .map((part) => part.trim().toLowerCase())
        .join('|');
    return key(this) == key(other);
  }
}

/// One line of packing supplies on a job: what, how many, and the
/// once-off price each that was quoted (doc 03).
@freezed
class SupplyLine with _$SupplyLine {
  const factory SupplyLine({
    required String id,
    @Default('') String label,
    @Default(0) int qty,
    @Default(0) int unitZar,
  }) = _SupplyLine;

  factory SupplyLine.fromJson(Map<String, dynamic> json) =>
      _$SupplyLineFromJson(json);
}

/// One once-off charge on a job, as its invoice lists it: a transport trip
/// ("Collection · Small Van", "Return delivery · Small Van"), a packing
/// supply or the packing helper. Written by the `bookPickup` function.
@freezed
class ChargeLine with _$ChargeLine {
  const factory ChargeLine({
    @Default('') String label,
    @Default(0) int amountZar,
  }) = _ChargeLine;

  factory ChargeLine.fromJson(Map<String, dynamic> json) =>
      _$ChargeLineFromJson(json);
}

/// Per-user notification delivery preferences (doc 03).
@freezed
class NotificationPrefs with _$NotificationPrefs {
  const factory NotificationPrefs({
    /// Booking received / confirmed / declined.
    @Default(true) bool bookingUpdatesEmail,
    @Default(true) bool pickupStartedEmail,
    @Default(false) bool pickupStartedSms,
    @Default(true) bool deliveryCompletedEmail,
    @Default(true) bool deliveryCompletedSms,
    @Default(true) bool invoiceReadyEmail,
    @Default(false) bool invoiceReadySms,
    @Default(true) bool storageThresholdEmail,
    @Default(false) bool storageThresholdSms,
  }) = _NotificationPrefs;

  factory NotificationPrefs.fromJson(Map<String, dynamic> json) =>
      _$NotificationPrefsFromJson(json);
}

/// A break within a driver shift (doc 03).
@freezed
class BreakPeriod with _$BreakPeriod {
  const factory BreakPeriod({
    required DateTime startedAt,
    DateTime? endedAt,
  }) = _BreakPeriod;

  factory BreakPeriod.fromJson(Map<String, dynamic> json) =>
      _$BreakPeriodFromJson(json);
}
