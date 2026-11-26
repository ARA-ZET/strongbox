import 'package:flutter_riverpod/flutter_riverpod.dart' show Ref;
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../core/models/invoice.dart';
import '../../../core/providers/tenant_provider.dart';
import '../../../core/utils/async_value_ext.dart';
import '../../../repositories/repository_providers.dart';
import '../../auth/providers/auth_provider.dart';

part 'billing_providers.g.dart';

/// A client's monthly invoices, newest first.
@riverpod
Stream<List<Invoice>> clientInvoices(Ref ref, String clientId) {
  final tenantId = ref.watch(currentTenantIdProvider);
  return ref
      .watch(subscriptionRepositoryProvider)
      .watchInvoices(tenantId, clientId);
}

/// Invoice actions. A client starts an online payment (the paystackWebhook
/// function settles the invoice when the charge is confirmed); for an EFT an
/// admin records the payment. The client's billing status follows via the
/// onInvoiceUpdated function.
@Riverpod(keepAlive: true)
class InvoiceActions extends _$InvoiceActions {
  @override
  FutureOr<void> build() {}

  /// Opens an online checkout for the client's own open [invoice]; returns
  /// the address to send them to.
  Future<Uri> startPayment(Invoice invoice, {String? returnUrl}) async {
    state = const AsyncLoading();
    final result = await AsyncValue.guard(() => ref
        .read(subscriptionRepositoryProvider)
        .startPayment(invoice, returnUrl: returnUrl));
    state = result.whenData((_) {});
    state.throwIfError();
    return result.requireValue;
  }

  /// Records that [invoice] was paid; [note] says how (bank, date, ref).
  Future<void> markPaid(Invoice invoice, {String? note}) async {
    final actorId = ref.read(currentActorIdProvider);
    state = const AsyncLoading();
    state = await AsyncValue.guard(() => ref
        .read(subscriptionRepositoryProvider)
        .markPaid(invoice, actorId: actorId, note: note));
    state.throwIfError();
  }

  /// Cancels [invoice] — billed in error, or written off.
  Future<void> voidInvoice(Invoice invoice, String reason) async {
    final actorId = ref.read(currentActorIdProvider);
    state = const AsyncLoading();
    state = await AsyncValue.guard(() => ref
        .read(subscriptionRepositoryProvider)
        .voidInvoice(invoice, actorId: actorId, reason: reason));
    state.throwIfError();
  }
}
