import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/constants/app_constants.dart';
import '../core/constants/enums.dart';
import '../core/theme/app_colors.dart';
import 'providers.dart';

final _navBadgeProvider = FutureProvider.autoDispose<bool>((ref) async {
  final currency = await ref.watch(primaryCurrencyProvider.future);
  final db = ref.watch(appDatabaseProvider);
  final rows = await (db.select(db.recurringPaymentOccurrences)
        ..where((t) => t.currency.equals(currency)))
      .get();
  final active = {
    PaymentOccurrenceStatus.upcoming.name,
    PaymentOccurrenceStatus.dueToday.name,
    PaymentOccurrenceStatus.overdue.name,
  };
  return rows.any((r) => active.contains(r.status));
});

class ShellScaffold extends ConsumerWidget {
  const ShellScaffold({super.key, required this.navigationShell});
  final StatefulNavigationShell navigationShell;

  int get _branch => navigationShell.currentIndex;

  int get _visualSelected {
    switch (_branch) {
      case 0:
        return 0;
      case 1:
        return 1;
      case 2:
        return 3;
      case 3:
        return 4;
      default:
        return 0;
    }
  }

  void _onVisualTap(BuildContext context, int visualIndex) {
    switch (visualIndex) {
      case 0:
        navigationShell.goBranch(0, initialLocation: _branch == 0);
        return;
      case 1:
        navigationShell.goBranch(1, initialLocation: _branch == 1);
        return;
      case 2:
        context.push(AppRoutes.addTransaction);
        return;
      case 3:
        navigationShell.goBranch(2, initialLocation: _branch == 2);
        return;
      case 4:
        navigationShell.goBranch(3, initialLocation: _branch == 3);
        return;
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final width = MediaQuery.sizeOf(context).width;
    final useRail = width >= 900;
    final selected = _visualSelected;
    final showBadge = ref.watch(_navBadgeProvider).valueOrNull ?? false;
    final bottomSafe = MediaQuery.paddingOf(context).bottom;

    Widget iconButton({
      required int visualIndex,
      required IconData icon,
      required IconData activeIcon,
      bool badge = false,
    }) {
      final active = selected == visualIndex;

      return Expanded(
        child: InkWell(
          borderRadius: BorderRadius.circular(22),
          splashColor: AppColors.purple.withValues(alpha: 0.12),
          highlightColor: Colors.transparent,
          onTap: () => _onVisualTap(context, visualIndex),
          child: SizedBox(
            height: 58,
            child: Stack(
              alignment: Alignment.center,
              children: [
                AnimatedScale(
                  duration: const Duration(milliseconds: 180),
                  scale: active ? 1.12 : 1,
                  child: Icon(
                    active ? activeIcon : icon,
                    size: 24,
                    color: active ? AppColors.purple : const Color(0xFF9CA3AF),
                  ),
                ),
                if (badge)
                  Positioned(
                    top: 14,
                    right: width < 400 ? 22 : 28,
                    child: Container(
                      width: 7,
                      height: 7,
                      decoration: const BoxDecoration(
                        color: Color(0xFFFF3B30),
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
    }

    // Pill glass stays under icons; center Add is painted ABOVE the glass.
    Widget floatingNav() {
      return Align(
        alignment: Alignment.bottomCenter,
        child: Padding(
          padding: EdgeInsets.fromLTRB(20, 0, 20, 8 + bottomSafe),
          child: SizedBox(
            height: 70,
            child: Stack(
              alignment: Alignment.bottomCenter,
              clipBehavior: Clip.none,
              children: [
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: Container(
                    height: 58,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.92),
                      borderRadius: BorderRadius.circular(28),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.7),
                        width: 0.8,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.06),
                          blurRadius: 18,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        iconButton(
                          visualIndex: 0,
                          icon: Icons.home_outlined,
                          activeIcon: Icons.home_rounded,
                        ),
                        iconButton(
                          visualIndex: 1,
                          icon: Icons.search_rounded,
                          activeIcon: Icons.search_rounded,
                        ),
                        const Expanded(child: SizedBox(height: 58)),
                        iconButton(
                          visualIndex: 3,
                          icon: Icons.layers_outlined,
                          activeIcon: Icons.layers_rounded,
                          badge: showBadge,
                        ),
                        iconButton(
                          visualIndex: 4,
                          icon: Icons.person_outline_rounded,
                          activeIcon: Icons.person_rounded,
                        ),
                      ],
                    ),
                  ),
                ),
                Positioned(
                  bottom: 8,
                  child: Material(
                    color: Colors.transparent,
                    elevation: 0,
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: () => _onVisualTap(context, 2),
                      child: Container(
                        width: 56,
                        height: 56,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: AppColors.hero,
                          border: Border.all(color: Colors.white, width: 3),
                          boxShadow: [
                            BoxShadow(
                              color: AppColors.purple.withValues(alpha: 0.35),
                              blurRadius: 16,
                              offset: const Offset(0, 6),
                            ),
                          ],
                        ),
                        child: const Icon(
                          Icons.add_rounded,
                          color: Colors.white,
                          size: 28,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    if (useRail) {
      return Scaffold(
        body: Row(
          children: [
            NavigationRail(
              selectedIndex: _branch,
              onDestinationSelected: (i) => navigationShell.goBranch(i),
              labelType: NavigationRailLabelType.all,
              destinations: const [
                NavigationRailDestination(
                  icon: Icon(Icons.home_outlined),
                  selectedIcon: Icon(Icons.home_rounded),
                  label: Text('Home'),
                ),
                NavigationRailDestination(
                  icon: Icon(Icons.search_rounded),
                  selectedIcon: Icon(Icons.search_rounded),
                  label: Text('Search'),
                ),
                NavigationRailDestination(
                  icon: Icon(Icons.layers_outlined),
                  selectedIcon: Icon(Icons.layers_rounded),
                  label: Text('Wallets'),
                ),
                NavigationRailDestination(
                  icon: Icon(Icons.person_outline_rounded),
                  selectedIcon: Icon(Icons.person_rounded),
                  label: Text('Profile'),
                ),
              ],
            ),
            const VerticalDivider(width: 1),
            Expanded(child: navigationShell),
          ],
        ),
      );
    }

    // Only pad scroll content; do NOT shrink page backgrounds.
    final media = MediaQuery.of(context);
    final shellMedia = media.copyWith(
      padding: media.padding.copyWith(bottom: 0),
      viewPadding: media.viewPadding.copyWith(bottom: 0),
    );

    return Scaffold(
      backgroundColor: const Color(0xFFF3F0F8),
      body: Stack(
        fit: StackFit.expand,
        children: [
          MediaQuery(
            data: shellMedia,
            child: Padding(
              // Keep last list items above the bar without hiding the wash.
              padding: EdgeInsets.only(bottom: 0),
              child: navigationShell,
            ),
          ),
          // Solid strip behind Android system navigation buttons.
          if (bottomSafe > 0)
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: bottomSafe,
              child: const ColoredBox(color: Color(0xFFF3F0F8)),
            ),
          floatingNav(),
        ],
      ),
    );
  }
}
