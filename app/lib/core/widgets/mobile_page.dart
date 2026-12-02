import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import 'brand_logo.dart';

/// What sits at the start of a [MobilePage]'s bar.
enum PageLeading {
  /// Nothing: a tab's root page.
  none,

  /// Back chevron: a page opened from a list or another page.
  back,

  /// Close (✕): a flow that covers the tabs (booking, a request).
  close,
}

/// A page on a phone, laid out the way native apps do it:
///
/// * [largeTitle] (tab roots): the title starts large under the bar and
///   tucks into it as the page scrolls, like iOS large titles.
/// * otherwise (pages opened from somewhere, flows): a slim bar with a back
///   or close button and the title.
///
/// The bar fills white and shows a hairline once content scrolls under it.
/// [child] is the page body; [bottomBar] pins a call to action above the
/// home indicator. Screens with a desktop layout use this only below 900px.
class MobilePage extends StatelessWidget {
  const MobilePage({
    super.key,
    required this.title,
    required this.child,
    this.largeTitle = false,
    this.collapsedTitle,
    this.leading = PageLeading.none,
    this.onLeading,
    this.fallbackRoute,
    this.actions = const [],
    this.padding = const EdgeInsets.fromLTRB(
      AppSpacing.md,
      AppSpacing.sm,
      AppSpacing.md,
      AppSpacing.xl,
    ),
    this.bottomBar,
    this.floatingActionButton,
    this.showBrand = false,
  });

  final String title;

  /// Bar title once a [largeTitle] has scrolled away (defaults to [title]),
  /// e.g. "Home" for a "Hi, Thandi" greeting.
  final String? collapsedTitle;

  final Widget child;
  final bool largeTitle;
  final PageLeading leading;

  /// Overrides the back / close action. By default it pops, or goes to
  /// [fallbackRoute] when there is nothing to pop (a page opened from a
  /// link).
  final VoidCallback? onLeading;
  final String? fallbackRoute;

  /// Icon buttons at the end of the bar.
  final List<Widget> actions;
  final EdgeInsets padding;

  /// Pinned under the page (e.g. a [PageBottomBar] with Continue). It
  /// handles its own safe area.
  final Widget? bottomBar;

  final Widget? floatingActionButton;

  /// The app's own bar on a portal's home tabs: the StrongBox logo and name
  /// on the left of the top bar (always shown, never centred), with
  /// [actions] on the right and the large [title] below it.
  final bool showBrand;

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;

    VoidCallback? leadingAction;
    if (leading != PageLeading.none) {
      leadingAction = onLeading ??
          () {
            if (context.canPop()) {
              context.pop();
            } else if (fallbackRoute != null) {
              context.go(fallbackRoute!);
            }
          };
    }

    return Scaffold(
      backgroundColor: AppColors.scaffold,
      body: CustomScrollView(
        slivers: [
          SliverPersistentHeader(
            pinned: true,
            delegate: _PageHeader(
              title: title,
              collapsedTitle: collapsedTitle ?? title,
              large: largeTitle,
              leading: leading,
              onLeading: leadingAction,
              actions: actions,
              topPadding: top,
              centerTitle: _centerTitle(Theme.of(context).platform),
              showBrand: showBrand,
            ),
          ),
          SliverPadding(
            padding: padding,
            sliver: SliverToBoxAdapter(child: child),
          ),
        ],
      ),
      bottomNavigationBar: bottomBar,
      floatingActionButton: floatingActionButton,
    );
  }

  /// iOS centres bar titles; Android starts them after the back button.
  static bool _centerTitle(TargetPlatform platform) =>
      platform == TargetPlatform.iOS || platform == TargetPlatform.macOS;
}

/// A white bar pinned under a [MobilePage] for its main action, above the
/// home indicator.
class PageBottomBar extends StatelessWidget {
  const PageBottomBar({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(top: BorderSide(color: AppColors.border, width: 0.5)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
              AppSpacing.md, AppSpacing.sm + 4, AppSpacing.md, AppSpacing.sm + 4),
          child: child,
        ),
      ),
    );
  }
}

/// The back (or close) button pages use in their own bars: an iOS chevron
/// on Apple devices, an arrow elsewhere.
class PageBackButton extends StatelessWidget {
  const PageBackButton({super.key, this.onPressed, this.close = false});

  final VoidCallback? onPressed;
  final bool close;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: close ? 'Close' : 'Back',
      icon: Icon(close ? Icons.close : Icons.adaptive.arrow_back),
      color: AppColors.navyDeep,
      onPressed: onPressed,
    );
  }
}

class _PageHeader extends SliverPersistentHeaderDelegate {
  _PageHeader({
    required this.title,
    required this.collapsedTitle,
    required this.large,
    required this.leading,
    required this.onLeading,
    required this.actions,
    required this.topPadding,
    required this.centerTitle,
    this.showBrand = false,
  });

  static const double _bar = 52;

  /// Room under the bar for the large title (28px, one line).
  static const double _largeArea = 52;

  final String title;
  final String collapsedTitle;
  final bool large;
  final PageLeading leading;
  final VoidCallback? onLeading;
  final List<Widget> actions;
  final double topPadding;
  final bool centerTitle;
  final bool showBrand;

  @override
  double get minExtent => topPadding + _bar;

  @override
  double get maxExtent => minExtent + (large ? _largeArea : 0);

  @override
  Widget build(
      BuildContext context, double shrinkOffset, bool overlapsContent) {
    final tt = Theme.of(context).textTheme;
    final range = maxExtent - minExtent;
    // 0 = fully expanded, 1 = large title tucked away.
    final collapse = range == 0 ? 1.0 : (shrinkOffset / range).clamp(0.0, 1.0);
    final scrolledUnder = shrinkOffset > range + 0.5;
    final barTitleOpacity =
        large ? ((collapse - 0.65) / 0.35).clamp(0.0, 1.0) : 1.0;

    final hasLeading = leading != PageLeading.none;
    final barTitle = Opacity(
      opacity: barTitleOpacity,
      child: Text(
        large ? collapsedTitle : title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        // Same as AppBarTheme, so pages with their own AppBar match.
        style: Theme.of(context).appBarTheme.titleTextStyle,
      ),
    );

    final bar = SizedBox(
      height: _bar,
      child: NavigationToolbar(
        centerMiddle: centerTitle && !showBrand,
        middleSpacing: hasLeading ? 0 : AppSpacing.md,
        leading: hasLeading
            ? PageBackButton(
                close: leading == PageLeading.close,
                onPressed: onLeading,
              )
            : null,
        middle: showBrand
            ? const Align(
                alignment: Alignment.centerLeft,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: BrandLogo(fontSize: 20),
                ),
              )
            : Semantics(header: true, child: barTitle),
        trailing: actions.isEmpty
            ? null
            : Padding(
                padding: const EdgeInsets.only(right: AppSpacing.xs),
                child: Row(mainAxisSize: MainAxisSize.min, children: actions),
              ),
      ),
    );

    return AnimatedContainer(
      duration: const Duration(milliseconds: 160),
      curve: Curves.easeOut,
      decoration: BoxDecoration(
        color: scrolledUnder ? AppColors.surface : AppColors.scaffold,
      ),
      // Hairline as a foreground: a border on `decoration` would add its
      // width to the padding and overflow the 52px bar.
      foregroundDecoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(
            color: scrolledUnder ? AppColors.border : Colors.transparent,
            width: 0.5,
          ),
        ),
      ),
      padding: EdgeInsets.only(top: topPadding),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          bar,
          if (large)
            Expanded(
              child: ClipRect(
                child: OverflowBox(
                  alignment: Alignment.bottomLeft,
                  minHeight: _largeArea,
                  maxHeight: _largeArea,
                  child: Opacity(
                    opacity: (1 - collapse * 1.4).clamp(0.0, 1.0),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(
                        AppSpacing.md,
                        0,
                        AppSpacing.md,
                        AppSpacing.sm + 2,
                      ),
                      child: Align(
                        alignment: Alignment.bottomLeft,
                        child: Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: tt.displayMedium,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  @override
  bool shouldRebuild(_PageHeader old) =>
      title != old.title ||
      collapsedTitle != old.collapsedTitle ||
      large != old.large ||
      leading != old.leading ||
      onLeading != old.onLeading ||
      actions != old.actions ||
      topPadding != old.topPadding ||
      centerTitle != old.centerTitle ||
      showBrand != old.showBrand;
}
