import '../../../core/models/job.dart';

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
