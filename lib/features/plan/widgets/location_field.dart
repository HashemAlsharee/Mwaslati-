import 'package:flutter/material.dart';
import '../../../core/theme/app_tokens.dart';

/// Scoped location search input field using [ValueListenableBuilder] on
/// [controller] for its clear button, avoiding coarse `setState` rebuilds.
class LocationField extends StatelessWidget {
  final TextEditingController controller;
  final FocusNode focusNode;
  final String labelText;
  final String hintText;
  final IconData prefixIcon;
  final Color prefixIconColor;
  final VoidCallback onTap;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;
  final VoidCallback? onMapPick;
  final String clearTooltip;

  const LocationField({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.labelText,
    required this.hintText,
    required this.prefixIcon,
    required this.prefixIconColor,
    required this.onTap,
    required this.onChanged,
    required this.onClear,
    this.onMapPick,
    this.clearTooltip = 'مسح',
  });

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final TextTheme textTheme = Theme.of(context).textTheme;

    return TextField(
      controller: controller,
      focusNode: focusNode,
      textDirection: TextDirection.rtl,
      textAlign: TextAlign.start,
      textInputAction: TextInputAction.search,
      style: textTheme.bodyMedium?.copyWith(color: scheme.onSurface),
      onTap: onTap,
      onChanged: onChanged,
      decoration: InputDecoration(
        labelText: labelText,
        hintText: hintText,
        floatingLabelBehavior: FloatingLabelBehavior.always,
        filled: true,
        fillColor: scheme.surfaceContainer,
        contentPadding: const EdgeInsetsDirectional.symmetric(
          horizontal: AppSpace.md,
          vertical: AppSpace.md,
        ),
        prefixIcon: Icon(prefixIcon, color: prefixIconColor, size: 20),
        suffixIcon: ValueListenableBuilder<TextEditingValue>(
          valueListenable: controller,
          builder: (
            BuildContext context,
            TextEditingValue value,
            Widget? _,
          ) {
            final bool hasText = value.text.isNotEmpty;
            if (!hasText && onMapPick == null) {
              return const SizedBox.shrink();
            }
            return Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (hasText)
                  IconButton(
                    constraints: const BoxConstraints(
                      minWidth: 48,
                      minHeight: 48,
                    ),
                    icon: Icon(
                      Icons.clear_rounded,
                      size: 18,
                      color: scheme.onSurfaceVariant,
                    ),
                    tooltip: clearTooltip,
                    onPressed: onClear,
                  ),
                if (onMapPick != null)
                  IconButton(
                    constraints: const BoxConstraints(
                      minWidth: 48,
                      minHeight: 48,
                    ),
                    icon: Icon(
                      Icons.place_outlined,
                      size: 20,
                      color: scheme.error,
                    ),
                    tooltip: 'اختيار من الخريطة',
                    onPressed: onMapPick,
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}
