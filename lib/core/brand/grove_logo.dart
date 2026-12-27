import 'package:flutter/material.dart';

/// Displays the user's exact Quiet Gram logo artwork untouched.
class QuietGramLogo extends StatelessWidget {
  const QuietGramLogo({
    super.key,
    this.size = 44,
    this.showTile = true,
  });

  final double size;
  final bool showTile;

  static const String assetPath = 'assets/images/quiet_gram_logo.jpg';

  @override
  Widget build(BuildContext context) {
    final radius = showTile ? size * 0.24 : 0.0;
    return Semantics(
      label: 'Quiet Gram logo',
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: Image.asset(
          assetPath,
          width: size,
          height: size,
          fit: BoxFit.cover,
          filterQuality: FilterQuality.high,
        ),
      ),
    );
  }
}

/// Backward-compatible alias so existing imports keep working cleanly.
class GroveLogo extends QuietGramLogo {
  const GroveLogo({super.key, super.size, super.showTile});
}
