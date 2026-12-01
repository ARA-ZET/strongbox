import 'package:firebase_storage/firebase_storage.dart';

import 'repository_base.dart';

/// The PDFs Cloud Functions file for each client — invoices, receipts and
/// signed contracts, under `{tenantId}/documents/{clientId}/…` (functions/
/// src/documents.js). Read-only here: no app writes there (storage.rules).
abstract interface class DocumentRepository {
  /// A link that opens the PDF at [storagePath] in the browser or a PDF
  /// viewer. Opening it by link needs no bucket CORS on the web.
  Future<Uri> link(String storagePath);
}

class StorageDocumentRepository implements DocumentRepository {
  StorageDocumentRepository(this.storage);

  final FirebaseStorage storage;

  @override
  Future<Uri> link(String storagePath) => guardRepo(() async =>
      Uri.parse(await storage.ref(storagePath).getDownloadURL()));
}
