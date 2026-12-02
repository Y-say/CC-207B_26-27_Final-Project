import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_theme.dart';

// Asks before any important action; returns true if the user confirms
Future<bool> showConfirmDialog(
  BuildContext context, {
  required String title,
  Widget? titleTrailing,
  String? subject,
  String? message,
  List<String> whatWillHappen = const [],
  required String actionLabel,
  String cancelLabel = 'Go back',
  bool destructive = false,
}) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Icon and title
              Row(
                children: [
                  CircleAvatar(
                    radius: 18,
                    backgroundColor: destructive
                        ? AppColors.dangerLight
                        : AppColors.primaryLight,
                    child: Icon(
                      Icons.error_outline,
                      color: destructive ? AppColors.danger : AppColors.primary,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Text(
                      title,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  if (titleTrailing != null) ...[
                    const SizedBox(width: AppSpacing.xs),
                    titleTrailing,
                  ],
                ],
              ),
              // What it's about, like "Grace Villanueva · Amoxil × 21"
              if (subject != null) ...[
                const SizedBox(height: AppSpacing.md),
                Text(
                  subject,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ],
              if (message != null) ...[
                const SizedBox(height: AppSpacing.md),
                Text(message, style: const TextStyle(color: AppColors.textMuted)),
              ],
              if (whatWillHappen.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.md),
                const Text(
                  'WHAT WILL HAPPEN',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textMuted,
                    letterSpacing: 0.5,
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                for (final point in whatWillHappen)
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                    child: Text('•  $point'),
                  ),
              ],
              const SizedBox(height: AppSpacing.lg),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.pop(context, false),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.text,
                        side: const BorderSide(color: AppColors.border),
                      ),
                      child: Text(cancelLabel),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: FilledButton(
                      onPressed: () => Navigator.pop(context, true),
                      style: destructive ? AppTheme.dangerButton : null,
                      child: Text(actionLabel),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    ),
  );
  return confirmed ?? false;
}
