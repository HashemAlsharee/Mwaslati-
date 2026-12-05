import 'package:flutter/material.dart';
import '../../theme/app_tokens.dart';
import '../../theme/transit_colors.dart';

/// Material 3 segmented toggle between GO (`'go'`, ذهاب) and BACK (`'back'`, عودة)
/// with directional icons and >= 48dp touch height.
class DirectionToggle extends StatelessWidget {
  final String selectedDirection;
  final ValueChanged<String> onChanged;
  final Color? activeColor;
  final bool hasBackDirection;

  const DirectionToggle({
    super.key,
    required this.selectedDirection,
    required this.onChanged,
    this.activeColor,
    this.hasBackDirection = true,
  });

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final TransitColors transit = TransitColors.of(context);
    final String normalized =
        hasBackDirection && selectedDirection.toLowerCase() == 'back'
            ? 'back'
            : 'go';
    final Color selectedBg = activeColor ?? scheme.primary;
    final Color selectedFg = transit.onLineColor(selectedBg);

    return SegmentedButton<String>(
      showSelectedIcon: false,
      style: ButtonStyle(
        minimumSize: WidgetStateProperty.all(const Size(48, 48)),
        backgroundColor: WidgetStateProperty.resolveWith((Set<WidgetState> s) {
          if (s.contains(WidgetState.selected)) return selectedBg;
          return scheme.surfaceContainer;
        }),
        foregroundColor: WidgetStateProperty.resolveWith((Set<WidgetState> s) {
          if (s.contains(WidgetState.selected)) return selectedFg;
          if (s.contains(WidgetState.disabled)) {
            return scheme.onSurfaceVariant.withValues(alpha: 0.55);
          }
          return scheme.onSurface;
        }),
        side: WidgetStateProperty.all(
          BorderSide(
            color: activeColor?.withValues(alpha: 0.45) ?? scheme.outlineVariant,
          ),
        ),
        shape: WidgetStateProperty.all(
          RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.input),
          ),
        ),
      ),
      segments: <ButtonSegment<String>>[
        const ButtonSegment<String>(
          value: 'go',
          icon: Icon(Icons.arrow_forward_rounded, size: 18),
          label: Text('ذهاب'),
        ),
        ButtonSegment<String>(
          value: 'back',
          icon: Icon(
            hasBackDirection ? Icons.arrow_back_rounded : Icons.block_rounded,
            size: 18,
          ),
          label: Text(hasBackDirection ? 'عودة' : 'اتجاه واحد'),
          enabled: hasBackDirection,
        ),
      ],
      selected: <String>{normalized},
      onSelectionChanged: (Set<String> selection) {
        if (selection.isNotEmpty) {
          if (selection.first == 'back' && !hasBackDirection) return;
          onChanged(selection.first);
        }
      },
    );
  }
}
