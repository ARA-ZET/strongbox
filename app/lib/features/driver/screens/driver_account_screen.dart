import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_radius.dart';
import '../../../core/theme/app_shadow.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/confirm_dialog.dart';
import '../../../core/widgets/grouped_list.dart';
import '../../../core/widgets/initials_avatar.dart';
import '../../../core/widgets/mobile_page.dart';
import '../../auth/providers/auth_provider.dart';
import '../providers/driver_jobs_providers.dart';
import '../providers/shift_providers.dart';
import '../widgets/driver_shell.dart';

/// Driver profile & account hub: who's signed in, today's numbers, shift,
/// issue reporting, sign out. Design: driver_profile_stats/screen.png.
class DriverAccountScreen extends ConsumerWidget {
  const DriverAccountScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider).valueOrNull;
    final jobsDone = ref.watch(driverJobsCompletedTodayProvider);
    final boxesHandled = ref.watch(driverBoxesHandledTodayProvider);
    final hasShift = ref.watch(activeShiftProvider).valueOrNull != null;
    final tt = Theme.of(context).textTheme;

    return MobilePage(
      title: 'Account',
      largeTitle: true,
      actions: const [DriverNotificationBell()],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          GroupedSection(children: [
            Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Row(
                children: [
                  InitialsAvatar(name: user?.name, size: 56),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(user?.name ?? 'Driver', style: tt.titleLarge),
                        if (user?.phone?.isNotEmpty == true)
                          Text(user!.phone!,
                              style: tt.bodyMedium
                                  ?.copyWith(color: AppColors.textSecondary)),
                        Text(hasShift ? 'On shift' : 'Off shift',
                            style: tt.bodySmall?.copyWith(
                              color: hasShift
                                  ? AppColors.statusSuccess
                                  : AppColors.textSecondary,
                              fontWeight: FontWeight.w600,
                            )),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ]),
          Padding(
            padding: const EdgeInsets.fromLTRB(
                AppSpacing.md, 0, AppSpacing.md, AppSpacing.sm),
            child: Text(
              'TODAY',
              style: tt.labelSmall?.copyWith(
                color: AppColors.textSecondary,
                letterSpacing: 0.6,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Row(
            children: [
              Expanded(
                child: _Stat(
                  icon: Icons.check_circle_outline,
                  value: '$jobsDone',
                  label: jobsDone == 1 ? 'Job completed' : 'Jobs completed',
                ),
              ),
              const SizedBox(width: AppSpacing.sm + 4),
              Expanded(
                child: _Stat(
                  icon: Icons.inventory_2_outlined,
                  value: '$boxesHandled',
                  label: 'Boxes handled',
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          GroupedSection(
            title: 'Work',
            children: [
              GroupedTile(
                icon: Icons.badge_outlined,
                title: hasShift ? 'Shift & E-ID' : 'Start a shift',
                onTap: () => context.go('/driver/shift'),
              ),
              GroupedTile(
                icon: Icons.qr_code_scanner,
                title: 'Quick scan',
                onTap: () => context.push('/driver/scan'),
              ),
              GroupedTile(
                icon: Icons.report_problem_outlined,
                title: 'Report an issue',
                subtitle: 'Vehicle, cargo, access or safety',
                onTap: () => context.push('/driver/report-issue'),
              ),
            ],
          ),
          GroupedSection(children: [
            GroupedTile(
              icon: Icons.logout,
              title: 'Sign out',
              destructive: true,
              onTap: () async {
                final ok = await showConfirmDialog(
                  context,
                  title: 'Sign out?',
                  message: hasShift
                      ? 'Your shift stays open. Sign back in to carry on.'
                      : 'You can sign back in any time.',
                  confirmLabel: 'Sign out',
                );
                if (ok) ref.read(authNotifierProvider.notifier).signOut();
              },
            ),
          ]),
        ],
      ),
    );
  }
}

/// One of today's numbers.
class _Stat extends StatelessWidget {
  const _Stat({required this.icon, required this.value, required this.label});

  final IconData icon;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: const BoxDecoration(
        color: AppColors.surface,
        borderRadius: AppRadius.md,
        boxShadow: AppShadow.card,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: AppColors.accentDeep, size: 20),
          const SizedBox(height: AppSpacing.sm + 4),
          Text(value, style: tt.displaySmall),
          Text(label, style: tt.bodySmall),
        ],
      ),
    );
  }
}
