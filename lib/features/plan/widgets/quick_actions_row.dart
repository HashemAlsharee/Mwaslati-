import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../core/theme/app_tokens.dart';
import '../state/plan_controller.dart';

/// Scoped row of quick actions below [RouteSearchCard]:
/// "Use my location" and "Pick from map".
class QuickActionsRow extends StatelessWidget {
  final VoidCallback onUseMyLocation;
  final VoidCallback onMapPickTo;

  const QuickActionsRow({
    super.key,
    required this.onUseMyLocation,
    required this.onMapPickTo,
  });

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final TextTheme textTheme = Theme.of(context).textTheme;
    final PlanController planController = context.read<PlanController>();

    return Wrap(
      spacing: AppSpace.sm,
      runSpacing: AppSpace.xs,
      children: [
        ValueListenableBuilder<TextEditingValue>(
          valueListenable: planController.fromController,
          builder: (
            BuildContext context,
            TextEditingValue value,
            Widget? _,
          ) {
            if (value.text.startsWith('موقعي الحالي')) {
              return const SizedBox.shrink();
            }
            return ActionChip(
              avatar: Icon(
                Icons.my_location_rounded,
                size: 16,
                color: scheme.primary,
              ),
              label: Text(
                'استخدم موقعي الحالي',
                style: textTheme.labelMedium?.copyWith(color: scheme.onSurface),
              ),
              onPressed: onUseMyLocation,
            );
          },
        ),
        ActionChip(
          avatar: Icon(
            Icons.add_location_alt_outlined,
            size: 16,
            color: scheme.error,
          ),
          label: Text(
            'اختيار من الخريطة',
            style: textTheme.labelMedium?.copyWith(color: scheme.onSurface),
          ),
          onPressed: onMapPickTo,
        ),
      ],
    );
  }
}
