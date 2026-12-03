import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../theme/app_radius.dart';
import '../theme/app_spacing.dart';
import '../theme/status_tone.dart';

export '../theme/status_tone.dart';

/// Pill-shaped status chip: picks its tone ([StatusTone]) — colour and icon
/// — from a status string.
///
/// Accepts enum `.name` values (camelCase, e.g. `inStorage`) as well as the
/// legacy snake_case forms. Pass [label] to override the derived text.
class StatusChip extends StatelessWidget {
  const StatusChip({super.key, required this.status, this.label});

  final String status;
  final String? label;

  /// Wording that reads better than the humanised enum name.
  /// Where the words differ from the humanised key — kept the same as the
  /// enums' `label`s (StorageStatusX, JobStatusX) so a status reads alike
  /// on every screen.
  static const _labels = {
    'pendingconfirmation': 'Awaiting confirmation',
    'pendingpickup': 'Awaiting pickup',
    'pendingdelivery': 'Delivery booked',
    'scheduled': 'Needs a driver',
    'assigned': 'Driver assigned',
    'pastdue': 'Overdue',
  };

  /// Icons that say more than their tone's: overdue is a warning, not a
  /// cancellation; a vehicle in maintenance is being worked on.
  static const _icons = {
    'pastdue': Icons.error_outline,
    'unpaid': Icons.error_outline,
    'open': Icons.receipt_long_outlined,
    'maintenance': Icons.build_outlined,
    'voided': Icons.block,
    'archived': Icons.lock_outline,
  };

  /// The words a chip shows for [status] when no [label] is passed.
  static String labelFor(String status) {
    final key = status.toLowerCase().replaceAll(RegExp('[_ ]'), '');
    return _labels[key] ?? _humanise(status);
  }

  @override
  Widget build(BuildContext context) {
    final key = status.toLowerCase().replaceAll(RegExp('[_ ]'), '');
    final tone = StatusTone.of(status);
    final (bg, fg, outline) = tone.colours;

    return Container(
      padding: const EdgeInsets.fromLTRB(AppSpacing.sm, AppSpacing.xs,
          AppSpacing.sm + AppSpacing.xs, AppSpacing.xs),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: AppRadius.pill,
        border: outline == null ? null : Border.all(color: outline),
      ),
      // Icon + a Flexible label in a min-size Row: natural width in an
      // unconstrained Row, ellipsised in a narrow table column instead of
      // overflowing. (A loose Flexible in a min-size Row is allowed even
      // when the width is unbounded.)
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(_icons[key] ?? tone.icon, size: 14, color: fg),
          const SizedBox(width: AppSpacing.xs),
          Flexible(
            child: Text(
              label ?? labelFor(status),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.inter(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                height: 1.35,
                color: fg,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// "inStorage" / "in_storage" → "In storage" (sentence case, like all
  /// app copy).
  static String _humanise(String raw) {
    final words = raw
        .replaceAll('_', ' ')
        .replaceAllMapped(RegExp('([a-z])([A-Z])'), (m) => '${m[1]} ${m[2]}')
        .split(' ')
        .where((w) => w.isNotEmpty)
        .map((w) => w.toLowerCase())
        .join(' ');
    return words.isEmpty ? words : '${words[0].toUpperCase()}${words.substring(1)}';
  }
}
