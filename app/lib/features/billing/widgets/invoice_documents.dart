import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/models/client.dart';
import '../../../core/models/invoice.dart';
import '../../../core/providers/business_settings_provider.dart';
import '../../../core/providers/price_catalog_provider.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/invoice_pdf.dart';
import '../../../repositories/repository_providers.dart';

/// Opens a PDF Cloud Functions filed for the client — an invoice, receipt
/// or signed contract — in a new tab on the web, or the phone's viewer.
Future<void> openDocument(
    BuildContext context, WidgetRef ref, String storagePath) async {
  final messenger = ScaffoldMessenger.of(context);
  try {
    final link =
        await ref.read(documentRepositoryProvider).link(storagePath);
    final opened = await launchUrl(
      link,
      mode: kIsWeb
          ? LaunchMode.platformDefault
          : LaunchMode.externalApplication,
      webOnlyWindowName: '_blank',
    );
    if (!opened) {
      throw const AppException(
          code: 'unavailable', message: 'Could not open the document.');
    }
  } catch (error) {
    messenger.showSnackBar(SnackBar(
        content: Text(error is AppException
            ? '${error.message} Try again.'
            : 'Could not open the document. Try again.')));
  }
}

/// The invoice's PDF: the copy filed when it was issued (and emailed), or —
/// for invoices from before PDFs were filed — one drawn here.
Future<void> openInvoicePdf(BuildContext context, WidgetRef ref,
    Invoice invoice, Client client) async {
  final path = invoice.pdfPath;
  if (path != null && path.isNotEmpty) return openDocument(context, ref, path);
  try {
    await printInvoice(
      invoice,
      client: client,
      business: ref.read(businessSettingsProvider),
      prices: ref.read(priceCatalogProvider),
    );
  } catch (error) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not create the PDF: $error')));
    }
  }
}

/// "Invoice PDF" and, once paid and filed, "Receipt PDF" — side by side,
/// wrapping on a narrow card.
class InvoiceDocumentButtons extends ConsumerWidget {
  const InvoiceDocumentButtons({
    super.key,
    required this.invoice,
    required this.client,
  });

  final Invoice invoice;
  final Client client;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final style = OutlinedButton.styleFrom(minimumSize: const Size(0, 44));
    final receipt = invoice.receiptPath;
    return Wrap(
      spacing: AppSpacing.sm,
      runSpacing: AppSpacing.sm,
      children: [
        OutlinedButton.icon(
          style: style,
          onPressed: () => openInvoicePdf(context, ref, invoice, client),
          icon: const Icon(Icons.picture_as_pdf_outlined, size: 18),
          label: const Text('Invoice PDF'),
        ),
        if (receipt != null && receipt.isNotEmpty)
          OutlinedButton.icon(
            style: style,
            onPressed: () => openDocument(context, ref, receipt),
            icon: const Icon(Icons.receipt_outlined, size: 18),
            label: const Text('Receipt PDF'),
          ),
      ],
    );
  }
}
