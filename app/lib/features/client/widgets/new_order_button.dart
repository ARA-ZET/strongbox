import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_radius.dart';
import '../../../core/theme/app_spacing.dart';

/// The two things a client orders: store more (book a pickup) or get items
/// back (request a delivery). Both open over the current page, so closing
/// the flow returns to it.
const _storeRoute = '/client/order';
const _returnRoute = '/client/requests/new';

/// Opens "Store more items" (quote → book a pickup).
void openStoreMore(BuildContext context) => context.push(_storeRoute);

/// Opens "Get items back" (request a delivery).
void openGetItemsBack(BuildContext context) => context.push(_returnRoute);

/// "Get items back" + "Store more items" side by side — page headers. On a
/// phone they share the row equally.
class OrderActions extends StatelessWidget {
  const OrderActions({super.key, this.canReturn = true, this.expand = false});

  /// False when nothing is in storage to send back.
  final bool canReturn;

  /// Stretch both buttons to fill the row (phones).
  final bool expand;

  @override
  Widget build(BuildContext context) {
    const size = Size(0, 44);
    const padding = EdgeInsets.symmetric(horizontal: AppSpacing.md);
    final back = OutlinedButton.icon(
      style: OutlinedButton.styleFrom(minimumSize: size, padding: padding),
      onPressed: canReturn ? () => openGetItemsBack(context) : null,
      icon: const Icon(Icons.local_shipping_outlined, size: 18),
      label: const Text('Get items back', maxLines: 1),
    );
    final store = ElevatedButton.icon(
      style: ElevatedButton.styleFrom(minimumSize: size, padding: padding),
      onPressed: () => openStoreMore(context),
      icon: const Icon(Icons.add, size: 18),
      // Shorter on phones, where the pair splits the width.
      label: Text(expand ? 'Store more' : 'Store more items', maxLines: 1),
    );

    if (expand) {
      return Row(
        children: [
          Expanded(child: back),
          const SizedBox(width: AppSpacing.sm),
          Expanded(child: store),
        ],
      );
    }
    return Wrap(
      spacing: AppSpacing.sm,
      runSpacing: AppSpacing.sm,
      children: [back, store],
    );
  }
}

/// The shell's "New" button. Desktop: a button with a menu of both kinds of
/// order. [compact] (phone header): a + icon that opens an action sheet.
class NewOrderMenu extends StatelessWidget {
  const NewOrderMenu({super.key, this.compact = false});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    if (compact) {
      return IconButton(
        tooltip: 'New order',
        icon: const Icon(Icons.add_circle_outline, color: AppColors.accentDeep),
        onPressed: () => showNewOrderSheet(context),
      );
    }

    final tt = Theme.of(context).textTheme;

    Widget option(
            IconData icon, String title, String subtitle, VoidCallback open) =>
        MenuItemButton(
          leadingIcon: Icon(icon, color: AppColors.accentDeep),
          onPressed: open,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(title, style: tt.titleSmall),
                Text(subtitle, style: tt.bodySmall),
              ],
            ),
          ),
        );

    return MenuAnchor(
      alignmentOffset: const Offset(0, AppSpacing.xs),
      menuChildren: [
        option(
          Icons.add_box_outlined,
          'Store more items',
          'Build a quote and book a pickup',
          () => openStoreMore(context),
        ),
        option(
          Icons.local_shipping_outlined,
          'Get items back',
          'Request a delivery from storage',
          () => openGetItemsBack(context),
        ),
      ],
      builder: (context, controller, _) => ElevatedButton.icon(
        style: ElevatedButton.styleFrom(
          minimumSize: const Size(0, 40),
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
        ),
        onPressed: () =>
            controller.isOpen ? controller.close() : controller.open(),
        icon: const Icon(Icons.add, size: 18),
        label: const Text('New order'),
      ),
    );
  }
}

/// Phone action sheet: "Store more items" / "Get items back".
Future<void> showNewOrderSheet(BuildContext context) {
  HapticFeedback.lightImpact();
  return showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    builder: (sheetContext) {
      final tt = Theme.of(sheetContext).textTheme;

      Widget option(IconData icon, Color well, String title, String subtitle,
              void Function(BuildContext) open) =>
          InkWell(
            borderRadius: AppRadius.md,
            onTap: () {
              Navigator.of(sheetContext).pop();
              open(context);
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.sm, vertical: AppSpacing.sm + 4),
              child: Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: well,
                      borderRadius: AppRadius.md,
                    ),
                    child: Icon(icon, color: AppColors.accentDeep),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(title, style: tt.titleMedium),
                        const SizedBox(height: 2),
                        Text(subtitle, style: tt.bodySmall),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right, color: AppColors.textHint),
                ],
              ),
            ),
          );

      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
              AppSpacing.sm, 0, AppSpacing.sm, AppSpacing.md),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                    AppSpacing.sm, 0, AppSpacing.sm, AppSpacing.sm),
                child: Text('New order', style: tt.headlineSmall),
              ),
              option(
                Icons.add_box_outlined,
                AppColors.skyTint,
                'Store more items',
                'Build a quote and book a pickup',
                openStoreMore,
              ),
              option(
                Icons.local_shipping_outlined,
                AppColors.skyTint,
                'Get items back',
                'Request a delivery from storage',
                openGetItemsBack,
              ),
            ],
          ),
        ),
      );
    },
  );
}
