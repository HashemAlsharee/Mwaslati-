import 'package:flutter/material.dart';
import '../../models/transport_enums.dart';
import '../../theme/app_tokens.dart';

/// Semantic status pill displaying both icon and Arabic label for [RecordStatus].
class StatusPill extends StatelessWidget {
  final RecordStatus status;

  const StatusPill({
    super.key,
    required this.status,
  });

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final TextTheme textTheme = Theme.of(context).textTheme;
    final bool isActive = status == RecordStatus.ACTIVE;

    final Color bg =
        isActive ? scheme.tertiaryContainer : scheme.surfaceContainerHigh;
    final Color fg =
        isActive ? scheme.onTertiaryContainer : scheme.onSurfaceVariant;

    return Container(
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: AppSpace.sm,
        vertical: AppSpace.xs,
      ),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(AppRadius.chip),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            isActive ? Icons.check_circle_outline : Icons.archive_outlined,
            size: 14,
            color: fg,
          ),
          const SizedBox(width: AppSpace.xs),
          Flexible(
            child: Text(
              isActive ? 'نشط' : 'مؤرشف',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: textTheme.labelSmall?.copyWith(color: fg),
            ),
          ),
        ],
      ),
    );
  }
}
