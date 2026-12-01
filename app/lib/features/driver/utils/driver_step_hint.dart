import '../../../core/enums/app_enums.dart';
import '../../../core/models/job.dart';

/// One line under the job's main button telling the driver what this step
/// is for, so a new driver never has to guess. Null when the button says it
/// all (not started, finished, cancelled).
String? driverStepHint(Job job) {
  final pickup = job.type == JobType.pickup;
  final delivery = job.type == JobType.delivery;
  switch (job.status) {
    case JobStatus.collected:
      return 'At the facility, scan each item in. The job is done when '
          'the last one is in.';
    case JobStatus.inProgress:
      break;
    default:
      return null;
  }
  if (delivery && job.departedAt == null) {
    return job.allUnitsScanned
        ? 'Everything is loaded. Tap when you set off — the client is told '
            "you're on the way."
        : 'Scan each item out of storage as you load it.';
  }
  if (job.arrivedAt == null) {
    return "Tap when you're at the door — the client is told you've arrived.";
  }
  if (pickup && !job.allUnitsScanned) {
    return 'Scan each box, then photograph it. Item not there? Tap '
        '"Not here" on it.';
  }
  if (pickup && !job.allCollectedPhotographed) {
    return 'Scan each box marked "Needs photo" to take its photo.';
  }
  if (pickup && job.contractAwaitingClient) {
    return 'The contract is on the client\'s phone. Once they sign, you '
        'countersign to finish.';
  }
  if (pickup && job.clientSignedOnTheirPhone) {
    return 'The client has signed on their phone. Countersign to finish.';
  }
  if (delivery && !job.allUnitsHandedOver) {
    return 'Scan each item as you hand it over.';
  }
  if (delivery && job.photoIds.isEmpty) {
    return 'Take at least one photo before the client signs.';
  }
  return pickup
      ? 'Go through the contract with the client: they sign on your '
          'phone or theirs, then you countersign.'
      : 'Hand your phone to the client to check the list and sign.';
}
