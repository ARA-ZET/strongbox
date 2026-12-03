import 'package:flutter/material.dart';

import 'app_colors.dart';

/// The stage a status is at. Each has its own hue *and* icon, so two
/// statuses never read alike — and colour is never the only cue.
enum StatusTone {
  /// Not started: pending pickup, to collect, void. Grey, clock.
  neutral,

  /// Waiting on someone: awaiting confirmation, an unpaid invoice. Amber,
  /// hourglass.
  waiting,

  /// Booked: confirmed, scheduled, assigned. Light blue, calendar tick.
  booked,

  /// Moving now: on the way, in transit, collected. Solid accent — the one
  /// filled chip, so live work stands out from everything at rest.
  active,

  /// Finished: in storage, delivered, paid. Green, tick.
  done,

  /// Stopped or overdue: cancelled, overdue, written off. Red, cross.
  problem;

  /// The tone for a status key: an enum `.name` (`inStorage`) or a legacy
  /// snake_case form (`in_storage`).
  static StatusTone of(String status) {
    final key = status.toLowerCase().replaceAll(RegExp('[_ ]'), '');
    return _tones[key] ?? StatusTone.neutral;
  }

  static const _tones = {
    'pendingconfirmation': waiting,
    'open': waiting,
    'maintenance': waiting,
    'scheduled': booked,
    'assigned': booked,
    'confirmed': booked,
    // A return that is booked, not moving: the item stays on the shelf
    // until the delivery day (which can be weeks ahead).
    'pendingdelivery': booked,
    'trialing': booked,
    'inprogress': active,
    'intransit': active,
    'collected': active,
    'onjob': active,
    'completed': done,
    'delivered': done,
    'instorage': done,
    'available': done,
    'paid': done,
    'active': done,
    'cancelled': problem,
    'critical': problem,
    'archived': problem,
    'unpaid': problem,
    'pastdue': problem,
    'outofservice': problem,
  };

  /// (fill, text/icon colour, outline) — the outline gives pale chips an
  /// edge on white cards.
  (Color, Color, Color?) get colours => switch (this) {
        neutral => (
            AppColors.statusPendingBg,
            AppColors.textSecondary,
            AppColors.border,
          ),
        waiting => (
            AppColors.statusPastDueBg,
            AppColors.statusPastDue,
            AppColors.statusPastDue.withValues(alpha: 0.3),
          ),
        booked => (
            AppColors.skyTint,
            AppColors.accentDeep,
            AppColors.accentDeep.withValues(alpha: 0.25),
          ),
        active => (AppColors.accent, AppColors.onAccent, null),
        done => (
            AppColors.statusSuccessBg,
            AppColors.statusSuccess,
            AppColors.statusSuccess.withValues(alpha: 0.3),
          ),
        problem => (
            AppColors.statusErrorBg,
            AppColors.statusError,
            AppColors.statusError.withValues(alpha: 0.3),
          ),
      };

  IconData get icon => switch (this) {
        neutral => Icons.schedule,
        waiting => Icons.hourglass_top,
        booked => Icons.event_available,
        active => Icons.local_shipping_outlined,
        done => Icons.check_circle_outline,
        problem => Icons.cancel_outlined,
      };
}
