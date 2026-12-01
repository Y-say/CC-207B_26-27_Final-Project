import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

// Reusable info icon button that shows contextual help text on tap or hover
class InfoTooltip extends StatelessWidget {
  const InfoTooltip({
    super.key,
    required this.message,
    this.iconSize = 18,
    this.iconColor = AppColors.textMuted,
  });

  final String message;
  final double iconSize;
  final Color iconColor;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: message,
      child: Semantics(
        label: message,
        button: true,
        child: Padding(
          padding: const EdgeInsets.all(4),
          child: Icon(
            Icons.info_outline,
            size: iconSize,
            color: iconColor,
          ),
        ),
      ),
    );
  }
}