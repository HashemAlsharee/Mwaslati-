import 'package:flutter/material.dart';
import '../../theme/app_tokens.dart';

/// Shared empty-state view with Arabic copy and optional primary action.
class EmptyStateView extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;
  final bool compact;

  const EmptyStateView({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    this.actionLabel,
    this.onAction,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final TextTheme textTheme = Theme.of(context).textTheme;
    final double avatarSize = compact ? 44 : 72;
    final double iconSize = compact ? 22 : 36;
    final double gap = compact ? AppSpace.sm : AppSpace.lg;

    return Center(
      child: Padding(
        padding: EdgeInsetsDirectional.all(compact ? AppSpace.md : AppSpace.xl),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 360),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: avatarSize,
                height: avatarSize,
                decoration: BoxDecoration(
                  color: scheme.primaryContainer,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  icon,
                  size: iconSize,
                  color: scheme.onPrimaryContainer,
                ),
              ),
              SizedBox(height: gap),
              Text(
                title,
                textAlign: TextAlign.center,
                style: compact ? textTheme.titleMedium : textTheme.titleLarge,
              ),
              const SizedBox(height: AppSpace.xs),
              Text(
                subtitle,
                textAlign: TextAlign.center,
                style: (compact ? textTheme.bodySmall : textTheme.bodyMedium)
                    ?.copyWith(color: scheme.onSurfaceVariant),
              ),
              if (actionLabel != null && onAction != null) ...[
                SizedBox(height: compact ? AppSpace.md : AppSpace.xl),
                FilledButton.icon(
                  onPressed: onAction,
                  icon: const Icon(Icons.explore_outlined),
                  label: Text(actionLabel!),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Shared error-state view surfacing cause + recovery action.
class ErrorStateView extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final String primaryLabel;
  final VoidCallback onPrimary;
  final String? secondaryLabel;
  final VoidCallback? onSecondary;
  final bool compact;

  const ErrorStateView({
    super.key,
    this.icon = Icons.error_outline_rounded,
    required this.title,
    required this.subtitle,
    required this.primaryLabel,
    required this.onPrimary,
    this.secondaryLabel,
    this.onSecondary,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final TextTheme textTheme = Theme.of(context).textTheme;
    final double avatarSize = compact ? 44 : 68;
    final double iconSize = compact ? 22 : 34;
    final double gap = compact ? AppSpace.sm : AppSpace.lg;

    return Center(
      child: Padding(
        padding: EdgeInsetsDirectional.all(compact ? AppSpace.md : AppSpace.xl),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 360),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: avatarSize,
                height: avatarSize,
                decoration: BoxDecoration(
                  color: scheme.errorContainer,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  icon,
                  size: iconSize,
                  color: scheme.onErrorContainer,
                ),
              ),
              SizedBox(height: gap),
              Text(
                title,
                textAlign: TextAlign.center,
                style: compact ? textTheme.titleMedium : textTheme.titleLarge,
              ),
              const SizedBox(height: AppSpace.xs),
              Text(
                subtitle,
                textAlign: TextAlign.center,
                style: (compact ? textTheme.bodySmall : textTheme.bodyMedium)
                    ?.copyWith(color: scheme.onSurfaceVariant),
              ),
              SizedBox(height: compact ? AppSpace.md : AppSpace.xl),
              Wrap(
                spacing: AppSpace.md,
                runSpacing: AppSpace.sm,
                alignment: WrapAlignment.center,
                children: [
                  FilledButton.icon(
                    onPressed: onPrimary,
                    icon: const Icon(Icons.refresh_rounded),
                    label: Text(primaryLabel),
                  ),
                  if (secondaryLabel != null && onSecondary != null)
                    TextButton(
                      onPressed: onSecondary,
                      child: Text(secondaryLabel!),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
