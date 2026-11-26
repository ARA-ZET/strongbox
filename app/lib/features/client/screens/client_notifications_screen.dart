import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/models/value_objects.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_radius.dart';
import '../../../core/theme/app_shadow.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/contact_us_card.dart';
import '../../../core/widgets/mobile_page.dart';
import '../../auth/providers/auth_provider.dart';
import '../../notifications/widgets/notification_inbox.dart';
import '../../notifications/widgets/push_permission_banner.dart';
import '../providers/client_providers.dart';

/// The client's notification inbox, then preferences grouped by category
/// with Email/SMS toggles.
/// Design: client_designs/notification_preferences/screen.png.
class ClientNotificationsScreen extends ConsumerStatefulWidget {
  const ClientNotificationsScreen({super.key});

  @override
  ConsumerState<ClientNotificationsScreen> createState() =>
      _ClientNotificationsScreenState();
}

class _ClientNotificationsScreenState
    extends ConsumerState<ClientNotificationsScreen> {
  NotificationPrefs? _prefs;
  bool _saving = false;

  Future<void> _save(NotificationPrefs prefs) async {
    setState(() => _saving = true);
    try {
      await ref.read(accountActionsProvider.notifier).savePrefs(prefs);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Preferences saved')),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not save preferences: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(currentUserProvider).valueOrNull;
    final tt = Theme.of(context).textTheme;
    final prefs = _prefs ?? user?.notificationPrefs;

    final phone = MediaQuery.sizeOf(context).width <= 900;
    // Phone: opened over the tabs, so it has its own bar with a back button.
    Widget frame(Widget body) => phone
        ? MobilePage(
            title: 'Notifications',
            leading: PageLeading.back,
            fallbackRoute: '/client/dashboard',
            child: body,
          )
        : body;

    if (user == null || prefs == null) {
      return frame(const Center(child: CircularProgressIndicator()));
    }

    void update(NotificationPrefs next) => setState(() => _prefs = next);

    return LayoutBuilder(builder: (context, constraints) {
      final desktop = constraints.maxWidth > 900;

      final content = Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (desktop) ...[
                  Text('Notifications', style: tt.displaySmall),
                  const SizedBox(height: AppSpacing.xs),
                  Text('Updates on your pickups, deliveries and billing',
                      style: tt.bodyMedium
                          ?.copyWith(color: AppColors.textSecondary)),
                  const SizedBox(height: AppSpacing.lg),
                ],
                const PushPermissionBanner(),
                const NotificationInbox(),
                const SizedBox(height: AppSpacing.xl),
                Text('Email & SMS preferences', style: tt.headlineSmall),
                const SizedBox(height: AppSpacing.sm + 4),
                Container(
                  clipBehavior: Clip.antiAlias,
                  decoration: const BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: AppRadius.md,
                    boxShadow: AppShadow.card,
                  ),
                  child: Column(
                    children: [
                      _headerRow(tt),
                      _sectionRow(tt, 'DELIVERY UPDATES'),
                      _prefRow(
                        tt,
                        title: 'Booking received & confirmed',
                        subtitle: 'When we receive, confirm or can\'t '
                            'confirm a pickup or delivery you booked.',
                        email: prefs.bookingUpdatesEmail,
                        sms: false,
                        onEmail: (v) =>
                            update(prefs.copyWith(bookingUpdatesEmail: v)),
                        onSms: null,
                      ),
                      _prefRow(
                        tt,
                        title: 'Driver on the way',
                        subtitle:
                            'Real-time alert when the courier begins transit '
                            'to your location.',
                        email: prefs.pickupStartedEmail,
                        sms: prefs.pickupStartedSms,
                        onEmail: (v) =>
                            update(prefs.copyWith(pickupStartedEmail: v)),
                        onSms: (v) =>
                            update(prefs.copyWith(pickupStartedSms: v)),
                      ),
                      _prefRow(
                        tt,
                        title: 'Delivery completed',
                        subtitle:
                            'Confirmation and proof of delivery once items '
                            'reach their destination.',
                        email: prefs.deliveryCompletedEmail,
                        sms: prefs.deliveryCompletedSms,
                        onEmail: (v) => update(
                            prefs.copyWith(deliveryCompletedEmail: v)),
                        onSms: (v) =>
                            update(prefs.copyWith(deliveryCompletedSms: v)),
                      ),
                      _sectionRow(tt, 'STORAGE UPDATES'),
                      _prefRow(
                        tt,
                        title: 'Storage threshold reached',
                        subtitle:
                            'Alert when you approach your plan\'s unit '
                            'allowance.',
                        email: prefs.storageThresholdEmail,
                        sms: prefs.storageThresholdSms,
                        onEmail: (v) => update(
                            prefs.copyWith(storageThresholdEmail: v)),
                        onSms: (v) =>
                            update(prefs.copyWith(storageThresholdSms: v)),
                      ),
                      _sectionRow(tt, 'BILLING'),
                      _prefRow(
                        tt,
                        title: 'Invoice ready',
                        subtitle:
                            'Notification when new monthly statements are '
                            'available for download.',
                        email: prefs.invoiceReadyEmail,
                        sms: prefs.invoiceReadySms,
                        onEmail: (v) =>
                            update(prefs.copyWith(invoiceReadyEmail: v)),
                        onSms: (v) =>
                            update(prefs.copyWith(invoiceReadySms: v)),
                        last: true,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: ElevatedButton.icon(
                    onPressed: _saving ? null : () => _save(prefs),
                    icon: _saving
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: AppColors.accentDeep),
                          )
                        : const Icon(Icons.save_outlined, size: 18),
                    label: const Text('Save Preferences'),
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                const ContactUsCard(dense: true),
              ],
      );

      if (!desktop) return frame(content);
      return SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 920),
            child: content,
          ),
        ),
      );
    });
  }

  Widget _headerRow(TextTheme tt) => Padding(
        padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md, vertical: AppSpacing.sm + 4),
        child: Row(
          children: [
            Expanded(
              child: Text('ALERT TYPE',
                  style: tt.bodySmall?.copyWith(
                      fontWeight: FontWeight.w600, letterSpacing: 0.5)),
            ),
            SizedBox(
              width: 72,
              child: Text('EMAIL',
                  textAlign: TextAlign.center,
                  style: tt.bodySmall?.copyWith(
                      fontWeight: FontWeight.w600, letterSpacing: 0.5)),
            ),
            SizedBox(
              width: 72,
              child: Text('SMS',
                  textAlign: TextAlign.center,
                  style: tt.bodySmall?.copyWith(
                      fontWeight: FontWeight.w600, letterSpacing: 0.5)),
            ),
          ],
        ),
      );

  Widget _sectionRow(TextTheme tt, String label) => Container(
        width: double.infinity,
        color: AppColors.surfaceContainer,
        padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md, vertical: AppSpacing.sm),
        child: Text(label,
            style: tt.bodySmall?.copyWith(
                fontWeight: FontWeight.w700,
                letterSpacing: 0.8,
                color: AppColors.accentDeep)),
      );

  Widget _prefRow(
    TextTheme tt, {
    required String title,
    required String subtitle,
    required bool email,
    required bool sms,
    required ValueChanged<bool> onEmail,
    /// Null when the update has no SMS option (the switch is disabled).
    required ValueChanged<bool>? onSms,
    bool last = false,
  }) =>
      Container(
        decoration: BoxDecoration(
          border: last
              ? null
              : const Border(bottom: BorderSide(color: AppColors.border)),
        ),
        padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md, vertical: AppSpacing.sm + 4),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: tt.labelLarge),
                  const SizedBox(height: 2),
                  Text(subtitle, style: tt.bodySmall),
                ],
              ),
            ),
            SizedBox(
              width: 72,
              child: Switch(
                value: email,
                activeThumbColor: Colors.white,
                activeTrackColor: AppColors.accent,
                onChanged: onEmail,
              ),
            ),
            SizedBox(
              width: 72,
              child: Switch(
                value: sms,
                activeThumbColor: Colors.white,
                activeTrackColor: AppColors.accent,
                onChanged: onSms,
              ),
            ),
          ],
        ),
      );
}
