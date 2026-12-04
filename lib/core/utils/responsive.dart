import 'package:flutter/material.dart';

class Breakpoints {
  Breakpoints._();
  static const double phone = 600;
  static const double tablet = 900;
}

/// Floating pill nav: bar 64 + outer pad 14 + breathing room.
class ShellInsets {
  ShellInsets._();

  static const double navBarHeight = 70;
  static const double navOuterPad = 14;
  static const double clearance = 92; // raised center Add + glass bar + gap

  /// Extra space when a page FAB must sit above the floating nav.
  static const double fabClearance = clearance + 72;

  static EdgeInsets listPadding(
    BuildContext context, {
    double horizontal = 16,
    double top = 8,
    bool hasFab = false,
  }) {
    final bottom = (hasFab ? fabClearance : clearance) +
        MediaQuery.paddingOf(context).bottom * 0; // shell already inflated
    return EdgeInsets.fromLTRB(horizontal, top, horizontal, bottom);
  }
}

extension ResponsiveContext on BuildContext {
  Size get screenSize => MediaQuery.sizeOf(this);
  double get screenWidth => screenSize.width;
  bool get isPhone => screenWidth < Breakpoints.phone;
  bool get isTablet =>
      screenWidth >= Breakpoints.phone && screenWidth < Breakpoints.tablet;
  bool get isWide => screenWidth >= Breakpoints.tablet;

  EdgeInsets get pagePadding {
    if (isWide) return const EdgeInsets.symmetric(horizontal: 32, vertical: 16);
    if (isTablet) {
      return const EdgeInsets.symmetric(horizontal: 24, vertical: 12);
    }
    return const EdgeInsets.symmetric(horizontal: 16, vertical: 8);
  }

  double get contentMaxWidth {
    if (isWide) return 720;
    if (isTablet) return 560;
    return screenWidth;
  }

  int get gridColumns {
    if (isWide) return 3;
    if (isTablet) return 2;
    return 2;
  }
}

/// Centers content and constrains width for readable forms on tablets.
class ResponsiveBody extends StatelessWidget {
  const ResponsiveBody({
    super.key,
    required this.child,
    this.padding,
    this.maxWidth,
  });

  final Widget child;
  final EdgeInsetsGeometry? padding;
  final double? maxWidth;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final max = maxWidth ?? context.contentMaxWidth;
        return Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: max.clamp(280, constraints.maxWidth),
              minWidth: 0,
            ),
            child: Padding(
              padding: padding ?? context.pagePadding,
              child: child,
            ),
          ),
        );
      },
    );
  }
}

/// Two-column on tablet+, single column on phones.
class ResponsiveFormGrid extends StatelessWidget {
  const ResponsiveFormGrid({
    super.key,
    required this.children,
    this.spacing = 12,
    this.runSpacing = 12,
  });

  final List<Widget> children;
  final double spacing;
  final double runSpacing;

  @override
  Widget build(BuildContext context) {
    final wide = !context.isPhone;
    if (!wide) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < children.length; i++) ...[
            children[i],
            if (i < children.length - 1) SizedBox(height: runSpacing),
          ],
        ],
      );
    }

    final rows = <Widget>[];
    for (var i = 0; i < children.length; i += 2) {
      final left = children[i];
      final right = i + 1 < children.length ? children[i + 1] : null;
      rows.add(
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: left),
            SizedBox(width: spacing),
            Expanded(child: right ?? const SizedBox.shrink()),
          ],
        ),
      );
      if (i + 2 < children.length) {
        rows.add(SizedBox(height: runSpacing));
      }
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: rows,
    );
  }
}
