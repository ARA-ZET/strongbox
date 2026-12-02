import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/models/app_user.dart';
import '../../../core/models/client.dart';
import '../../../core/models/value_objects.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_radius.dart';
import '../../../core/theme/app_shadow.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/responsive.dart';
import '../../../core/widgets/confirm_dialog.dart';
import '../../../core/widgets/contact_us_card.dart';
import '../../../core/widgets/grouped_list.dart';
import '../../../core/widgets/initials_avatar.dart';
import '../../../core/widgets/mobile_page.dart';
import '../../../core/widgets/secondary_button.dart';
import '../../auth/providers/auth_provider.dart';
import '../providers/client_providers.dart';
import '../widgets/account_closure_section.dart';
import '../widgets/client_shell.dart';
import '../../../core/utils/public_ref.dart';

/// Account settings: personal info, security, closing the account.
/// Design: client_designs/account_settings/screen.png.
class ClientAccountScreen extends ConsumerStatefulWidget {
  const ClientAccountScreen({super.key});

  @override
  ConsumerState<ClientAccountScreen> createState() =>
      _ClientAccountScreenState();
}

class _ClientAccountScreenState extends ConsumerState<ClientAccountScreen> {
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _address = TextEditingController();
  bool _seeded = false;
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _address.dispose();
    super.dispose();
  }

  void _seed() {
    if (_seeded) return;
    final user = ref.read(currentUserProvider).valueOrNull;
    final client = ref.read(currentClientProvider).valueOrNull;
    if (user == null) return;
    _name.text = user.name;
    _phone.text = user.phone ?? '';
    _address.text = client?.address.line1 ?? '';
    _seeded = true;
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      final actions = ref.read(accountActionsProvider.notifier);
      await actions.updateProfile(
          name: _name.text.trim(), phone: _phone.text.trim());
      await actions.updateAddress(Address(line1: _address.text.trim()));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Changes saved')),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not save changes: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _changePassword() async {
    final email = ref.read(currentUserProvider).valueOrNull?.email;
    if (email == null || email.isEmpty) return;
    await ref.read(authNotifierProvider.notifier).resetPassword(email);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Password reset email sent to $email')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(currentUserProvider).valueOrNull;
    final client = ref.watch(currentClientProvider).valueOrNull;
    final tt = Theme.of(context).textTheme;
    _seed();

    return LayoutBuilder(builder: (context, constraints) {
      final desktop = constraints.maxWidth > 900;

      final profileRail = Container(
        padding: EdgeInsets.all(context.cardPadding),
        decoration: const BoxDecoration(
          color: AppColors.surface,
          borderRadius: AppRadius.md,
          boxShadow: AppShadow.card,
        ),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.accent, width: 2.5),
              ),
              child: InitialsAvatar(name: user?.name, size: 72),
            ),
            const SizedBox(height: AppSpacing.sm + 4),
            Text(user?.name ?? '—', style: tt.titleMedium),
            Text(user?.email ?? '', style: tt.bodySmall),
            const SizedBox(height: AppSpacing.sm),
            if (client != null)
              Container(
                padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.sm + 4, vertical: 4),
                decoration: const BoxDecoration(
                  color: AppColors.surfaceContainer,
                  borderRadius: AppRadius.pill,
                ),
                child: Text(
                  'ACCOUNT ${clientRef(client.id)}',
                  style: tt.bodySmall?.copyWith(letterSpacing: 0.5),
                ),
              ),
            const SizedBox(height: AppSpacing.md),
            Material(
              color: Colors.transparent,
              borderRadius: AppRadius.sm,
              clipBehavior: Clip.antiAlias,
              child: ListTile(
                dense: true,
                leading: const Icon(Icons.notifications_outlined),
                title: const Text('Notification settings'),
                onTap: () => context.push('/client/notifications'),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            SecondaryButton(
              label: 'Sign out',
              icon: Icons.logout,
              onPressed: () =>
                  ref.read(authNotifierProvider.notifier).signOut(),
            ),
          ],
        ),
      );

      final content = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Personal settings ------------------------------------------------
          Container(
            padding: EdgeInsets.all(context.cardPadding),
            decoration: const BoxDecoration(
              color: AppColors.surface,
              borderRadius: AppRadius.md,
              boxShadow: AppShadow.card,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Personal details', style: tt.headlineSmall),
                const SizedBox(height: AppSpacing.lg),
                LayoutBuilder(builder: (context, constraints) {
                  final wide = constraints.maxWidth > 560;
                  final name = _field('Full name', _name, tt);
                  final email = _lockedField(
                      'Email address', user?.email ?? '', tt);
                  if (wide) {
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: name),
                        const SizedBox(width: AppSpacing.md),
                        Expanded(child: email),
                      ],
                    );
                  }
                  return Column(children: [
                    name,
                    const SizedBox(height: AppSpacing.md),
                    email,
                  ]);
                }),
                const SizedBox(height: AppSpacing.md),
                _field('Phone number', _phone, tt),
                const SizedBox(height: AppSpacing.md),
                _field('Default delivery address', _address, tt),
                const SizedBox(height: AppSpacing.lg),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: _saving
                          ? null
                          : () {
                              _seeded = false;
                              setState(_seed);
                            },
                      child: const Text('Discard'),
                    ),
                    const SizedBox(width: AppSpacing.sm + 4),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                          minimumSize: Size(0, context.buttonHeight)),
                      onPressed: _saving ? null : _save,
                      child: _saving
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: AppColors.accentDeep),
                            )
                          : const Text('Save changes'),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          // Security ---------------------------------------------------------
          Container(
            padding: EdgeInsets.all(context.cardPadding),
            decoration: const BoxDecoration(
              color: AppColors.surface,
              borderRadius: AppRadius.md,
              boxShadow: AppShadow.card,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.shield_outlined,
                        color: AppColors.navy),
                    const SizedBox(width: AppSpacing.sm),
                    Text('Security', style: tt.titleMedium),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Password', style: tt.labelLarge),
                          Text('We\'ll email you a reset link',
                              style: tt.bodySmall),
                        ],
                      ),
                    ),
                    OutlinedButton(
                      style: OutlinedButton.styleFrom(
                          minimumSize: Size(0, context.buttonHeight)),
                      onPressed: _changePassword,
                      child: const Text('Change password'),
                    ),
                  ],
                ),
                const Divider(height: AppSpacing.xl),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                            spacing: AppSpacing.sm,
                            runSpacing: AppSpacing.xs,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text('Two-factor authentication',
                                  style: tt.labelLarge?.copyWith(
                                      color: AppColors.textHint)),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: AppSpacing.sm,
                                    vertical: 2),
                                decoration: const BoxDecoration(
                                  color: AppColors.surfaceContainer,
                                  borderRadius: AppRadius.pill,
                                ),
                                child: Text('COMING SOON',
                                    style: tt.bodySmall?.copyWith(
                                        fontSize: 10,
                                        letterSpacing: 0.5)),
                              ),
                            ],
                          ),
                          Text('Add an extra layer of security to your vault',
                              style: tt.bodySmall
                                  ?.copyWith(color: AppColors.textHint)),
                        ],
                      ),
                    ),
                    const Switch(value: false, onChanged: null),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          // Closing the account --------------------------------------------
          const AccountClosureSection(),
        ],
      );

      if (!desktop) return _phoneLayout(user, client, tt);

      return SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(width: 300, child: profileRail),
                const SizedBox(width: AppSpacing.lg),
                Expanded(child: content),
              ],
            ),
            const SizedBox(height: AppSpacing.lg),
            const ContactUsCard(dense: true),
          ],
        ),
      );
    });
  }

  /// Phone: a settings screen — who you are, grouped settings, and sign
  /// out at the bottom where phones put it.
  Widget _phoneLayout(AppUser? user, Client? client, TextTheme tt) {
    return MobilePage(
      title: 'Account',
      largeTitle: true,
      showBrand: true,
      actions: const [NotificationBell()],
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
                        Text(user?.name ?? '—', style: tt.titleLarge),
                        Text(user?.email ?? '',
                            style: tt.bodyMedium
                                ?.copyWith(color: AppColors.textSecondary),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis),
                        if (client != null)
                          Text('Account ${clientRef(client.id)}',
                              style: tt.bodySmall),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ]),
          GroupedSection(
            title: 'Personal details',
            children: [
              Padding(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _field('Full name', _name, tt),
                    const SizedBox(height: AppSpacing.md),
                    _lockedField('Email address', user?.email ?? '', tt),
                    const SizedBox(height: AppSpacing.md),
                    _field('Phone number', _phone, tt),
                    const SizedBox(height: AppSpacing.md),
                    _field('Default delivery address', _address, tt),
                    const SizedBox(height: AppSpacing.lg),
                    Row(
                      children: [
                        TextButton(
                          onPressed: _saving
                              ? null
                              : () {
                                  _seeded = false;
                                  setState(_seed);
                                },
                          child: const Text('Discard'),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: ElevatedButton(
                            onPressed: _saving ? null : _save,
                            child: _saving
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: AppColors.accentDeep),
                                  )
                                : const Text('Save changes'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          GroupedSection(
            title: 'Preferences',
            children: [
              GroupedTile(
                icon: Icons.notifications_outlined,
                title: 'Notifications',
                subtitle: 'Updates and email / SMS alerts',
                onTap: () => context.push('/client/notifications'),
              ),
            ],
          ),
          GroupedSection(
            title: 'Security',
            children: [
              GroupedTile(
                icon: Icons.lock_reset,
                title: 'Change password',
                subtitle: 'We\'ll email you a secure link',
                onTap: _changePassword,
              ),
              GroupedTile(
                icon: Icons.shield_outlined,
                title: 'Two-factor authentication',
                subtitle: 'Coming soon',
              ),
            ],
          ),
          const AccountClosureSection(),
          const SizedBox(height: AppSpacing.lg),
          GroupedSection(children: [
            GroupedTile(
              icon: Icons.logout,
              title: 'Sign out',
              destructive: true,
              onTap: () async {
                final ok = await showConfirmDialog(
                  context,
                  title: 'Sign out?',
                  message: 'You can sign back in any time with your email.',
                  confirmLabel: 'Sign out',
                );
                if (ok) ref.read(authNotifierProvider.notifier).signOut();
              },
            ),
          ]),
          const ContactUsCard(dense: true),
        ],
      ),
    );
  }

  Widget _field(String label, TextEditingController controller, TextTheme tt) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: tt.labelLarge),
        const SizedBox(height: AppSpacing.sm),
        TextField(controller: controller),
      ],
    );
  }

  Widget _lockedField(String label, String value, TextTheme tt) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: tt.labelLarge),
        const SizedBox(height: AppSpacing.sm),
        TextField(
          controller: TextEditingController(text: value),
          readOnly: true,
          enabled: false,
          decoration:
              const InputDecoration(suffixIcon: Icon(Icons.lock_outline)),
        ),
      ],
    );
  }
}
