import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../providers/business_settings_provider.dart';
import '../theme/app_colors.dart';
import '../theme/app_radius.dart';
import '../theme/app_spacing.dart';

/// "Need help? Contact us" card: the business phone and email, tap to
/// call or write.
///
/// StrongBox is a new business; this is the trust signal that a person is
/// reachable at any stage, not just a self-serve flow. Used on
/// login/register and across the client portal (doc: not in the original
/// spec docs — added on direct request).
class ContactUsCard extends ConsumerWidget {
  const ContactUsCard({
    super.key,
    this.title = 'Need help? Contact us',
    this.subtitle,
    this.dense = false,
  });

  final String title;

  /// Optional line under the title.
  final String? subtitle;

  /// Tighter padding for screens where the card is a secondary element
  /// (e.g. below a data table) rather than the page's main content.
  final bool dense;

  Future<void> _launch(String uri) =>
      launchUrl(Uri.parse(uri), mode: LaunchMode.externalApplication);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tt = Theme.of(context).textTheme;
    final contact = ref.watch(businessSettingsProvider);

    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(dense ? AppSpacing.md : AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainer,
        borderRadius: AppRadius.md,
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.support_agent, color: AppColors.navy, size: 20),
              const SizedBox(width: AppSpacing.sm),
              Expanded(child: Text(title, style: tt.titleMedium)),
            ],
          ),
          if (subtitle != null) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(
              subtitle!,
              style: tt.bodyMedium?.copyWith(color: AppColors.textSecondary),
            ),
          ],
          const SizedBox(height: AppSpacing.xs),
          // Phone and email always share one line: on a narrow phone the
          // line shrinks to fit instead of wrapping.
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _ContactLink(
                  icon: Icons.call,
                  label: contact.contactPhone,
                  onTap: () => _launch(contact.phoneUri),
                ),
                const SizedBox(width: AppSpacing.md),
                _ContactLink(
                  icon: Icons.email_outlined,
                  label: contact.contactEmail,
                  onTap: () => _launch(contact.emailUri),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ContactLink extends StatelessWidget {
  const _ContactLink({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    return InkWell(
      onTap: onTap,
      borderRadius: AppRadius.sm,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 18, color: AppColors.accentDeep),
            const SizedBox(width: 6),
            Text(
              label,
              style: tt.bodyMedium?.copyWith(
                color: AppColors.accentDeep,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
