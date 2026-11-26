import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/models/invoice.dart';
import '../../../core/utils/currency.dart';
import '../../../core/widgets/primary_button.dart';
import '../providers/billing_providers.dart';

/// Where the checkout sends the client back to: [page] (the page they are
/// on) without any query — the checkout adds its own reference on the way
/// back, and a previous visit's must not pile up.
String checkoutReturnUrl(Uri page) {
  final clean = Uri(
    scheme: page.scheme,
    host: page.host,
    port: page.hasPort ? page.port : null,
    path: page.path,
  ).toString();
  // Hash routing keeps the route (and its query) in the fragment.
  final route = page.fragment.split('?').first;
  return route.isEmpty ? clean : '$clean#$route';
}

/// Whether [page] is a return from the checkout, which appends the payment's
/// `reference` — to the address, or to the route when it is in the fragment.
bool isCheckoutReturn(Uri page) =>
    page.queryParameters.containsKey('reference') ||
    (Uri.tryParse(page.fragment)?.queryParameters.containsKey('reference') ??
        false);

/// Sends the client to the online checkout for [invoice]. On the web the
/// checkout replaces this page and returns here afterwards; elsewhere it
/// opens in the browser. The invoice turns paid by itself once the payment
/// is confirmed — the billing screen streams it. Returns false (after a
/// snackbar) when the checkout could not be opened.
Future<bool> payInvoiceOnline(
    BuildContext context, WidgetRef ref, Invoice invoice) async {
  final messenger = ScaffoldMessenger.of(context);
  try {
    final checkout =
        await ref.read(invoiceActionsProvider.notifier).startPayment(
              invoice,
              returnUrl: kIsWeb ? checkoutReturnUrl(Uri.base) : null,
            );
    final opened = await launchUrl(
      checkout,
      mode: kIsWeb
          ? LaunchMode.platformDefault
          : LaunchMode.externalApplication,
      webOnlyWindowName: '_self',
    );
    if (!opened) {
      throw const AppException(
        code: 'unavailable',
        message: 'Could not open the payment page. Try again, or pay by EFT.',
      );
    }
    return true;
  } catch (error) {
    messenger.showSnackBar(SnackBar(
        content: Text(error is AppException
            ? error.message
            : 'Could not start the payment. Try again, or pay by EFT.')));
    return false;
  }
}

/// "Pay R1,180.00 now" for one open invoice.
class PayNowButton extends ConsumerStatefulWidget {
  const PayNowButton({super.key, required this.invoice});

  final Invoice invoice;

  @override
  ConsumerState<PayNowButton> createState() => _PayNowButtonState();
}

class _PayNowButtonState extends ConsumerState<PayNowButton> {
  bool _opening = false;

  Future<void> _pay() async {
    setState(() => _opening = true);
    await payInvoiceOnline(context, ref, widget.invoice);
    // On the web a successful launch navigates away; if we are still here
    // (it failed, or the checkout opened in another app) allow another try.
    if (mounted) setState(() => _opening = false);
  }

  @override
  Widget build(BuildContext context) => PrimaryButton(
        label: 'Pay ${formatZarExact(widget.invoice.amount)} now',
        icon: Icons.lock_outline,
        loading: _opening,
        onPressed: _pay,
      );
}
