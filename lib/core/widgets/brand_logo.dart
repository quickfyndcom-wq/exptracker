import 'package:flutter/material.dart';

/// FinTrack brand mark / wordmark assets.
class BrandLogo extends StatelessWidget {
  const BrandLogo({
    super.key,
    this.markOnly = false,
    this.onDark = false,
    this.height = 36,
  });

  /// Icon-only wallet mark.
  final bool markOnly;

  /// White wordmark for dark backgrounds.
  final bool onDark;

  final double height;

  static const lightFull = 'assets/images/fintrack_logo.png';
  static const darkFull = 'assets/images/fintrack_logo_dark.png';
  static const lightMark = 'assets/images/fintrack_mark.png';
  static const darkMark = 'assets/images/fintrack_mark_dark.png';

  @override
  Widget build(BuildContext context) {
    final path = markOnly
        ? (onDark ? darkMark : lightMark)
        : (onDark ? darkFull : lightFull);

    final aspect = markOnly ? 1.0 : (1024 / 341);
    final width = markOnly ? height : height * aspect;

    return Image.asset(
      path,
      height: height,
      width: width,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.high,
      semanticLabel: 'FinTrack',
    );
  }
}
