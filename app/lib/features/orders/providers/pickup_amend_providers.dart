import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../core/enums/app_enums.dart';
import '../../../core/models/job.dart';
import '../../../core/utils/async_value_ext.dart';
import '../../../repositories/booking_repository.dart';
import '../../../repositories/repository_providers.dart';

part 'pickup_amend_providers.g.dart';

/// Who is changing a pickup's items — it decides when they may, and whether
/// they can re-measure an item (driver and ops).
enum PickupEditor { client, driver, admin }

/// Whether [editor] may change [job]'s items now: the client until the
/// driver arrives, the driver at the door, ops any time — and nobody once
/// the client has signed. The amendPickup function applies the same rules.
bool canAmendPickup(Job job, PickupEditor editor) {
  if (job.type != JobType.pickup) return false;
  final notStarted =
      job.status == JobStatus.pendingConfirmation || job.status.isDispatchable;
  final underWay = job.status == JobStatus.inProgress;
  return switch (editor) {
    PickupEditor.client =>
      notStarted || (underWay && job.arrivedAt == null),
    PickupEditor.driver => underWay && job.arrivedAt != null,
    PickupEditor.admin => notStarted || underWay,
  };
}

/// Adds, removes, re-sizes or re-measures a pickup's items before the
/// client signs.
@Riverpod(keepAlive: true)
class PickupAmendments extends _$PickupAmendments {
  @override
  FutureOr<void> build() {}

  Future<AmendedPickup> _run(Future<AmendedPickup> Function() op) async {
    state = const AsyncLoading();
    final result = await AsyncValue.guard(op);
    state = result.whenData((_) {});
    state.throwIfError();
    return result.requireValue;
  }

  Future<AmendedPickup> add(
    Job job, {
    Map<String, int> boxes = const {},
    Map<String, int> loose = const {},
    List<MeasuredItem> measured = const [],
  }) =>
      _run(() => ref.read(bookingRepositoryProvider).amendPickup(job.id,
          boxes: boxes, loose: loose, measured: measured));

  Future<AmendedPickup> remove(Job job, String unitId) =>
      _run(() => ref
          .read(bookingRepositoryProvider)
          .amendPickup(job.id, removeUnitIds: [unitId]));

  Future<AmendedPickup> resize(Job job, String unitId, String priceKey) =>
      _run(() => ref
          .read(bookingRepositoryProvider)
          .amendPickup(job.id, resize: {unitId: priceKey}));

  /// The driver (or ops) measured [unitId] at the door: reprice it by size.
  Future<AmendedPickup> remeasure(
    Job job,
    String unitId,
    (int, int, int) sides,
  ) =>
      _run(() => ref.read(bookingRepositoryProvider).amendPickup(job.id,
          remeasure: {unitId: sides}));
}
