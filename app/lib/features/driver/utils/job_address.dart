import '../../../core/models/job.dart';
import '../../../core/utils/phone.dart';

/// The job's address on one line ("12 Long Street, Apt 4B, Cape Town,
/// 8001"), or '' when it has none. Shown on job cards and used as the
/// Maps search when navigating.
String jobAddressLine(Job job) {
  final address = job.address;
  return [
    address.line1,
    address.line2,
    address.city,
    address.postCode,
  ].where((part) => part != null && part.trim().isNotEmpty).join(', ');
}

/// Who the driver is visiting: the name saved on the job at dispatch, else
/// [names] (an admin viewing the driver app can read every client), else
/// "Client".
String jobClientName(Job job, Map<String, String> names) {
  final saved = job.clientName?.trim() ?? '';
  return saved.isNotEmpty ? saved : names[job.clientId] ?? 'Client';
}

/// `tel:` link for the client's phone saved on the job, or null.
String? jobClientPhoneUri(Job job) => telUri(job.clientPhone);
