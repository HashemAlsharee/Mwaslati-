import 'package:flutter/material.dart';
import '../../theme/app_tokens.dart';

/// Search field + passenger capacity filter chips shared by Home & Favorites.
class LineFilterBar extends StatefulWidget {
  final String query;
  final String? selectedCapacity;
  final ValueChanged<String> onQueryChanged;
  final ValueChanged<String?> onCapacityChanged;
  final String hintText;

  const LineFilterBar({
    super.key,
    required this.query,
    required this.selectedCapacity,
    required this.onQueryChanged,
    required this.onCapacityChanged,
    this.hintText = 'ابحث باسم الحي أو المحطة...',
  });

  @override
  State<LineFilterBar> createState() => _LineFilterBarState();
}

class _LineFilterBarState extends State<LineFilterBar> {
  late final TextEditingController _controller;

  static const List<({String? value, String label})> _capacities =
      <({String? value, String label})>[
    (value: null, label: 'الكل'),
    (value: '7', label: '7 ركاب'),
    (value: '14', label: '14 راكب'),
    (value: '24', label: '24 راكب'),
  ];

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.query);
  }

  @override
  void didUpdateWidget(covariant LineFilterBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.query != _controller.text) {
      _controller.text = widget.query;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final TextTheme textTheme = Theme.of(context).textTheme;

    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(
        AppSpace.lg,
        AppSpace.xs,
        AppSpace.lg,
        AppSpace.xs,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          TextField(
            controller: _controller,
            onChanged: widget.onQueryChanged,
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hintText: widget.hintText,
              isDense: true,
              contentPadding: const EdgeInsetsDirectional.symmetric(
                horizontal: AppSpace.md,
                vertical: AppSpace.sm,
              ),
              filled: true,
              fillColor: scheme.surfaceContainerLow,
              prefixIcon: const Icon(Icons.search_rounded, size: 18),
              suffixIcon: widget.query.isNotEmpty
                  ? IconButton(
                      tooltip: 'مسح البحث',
                      icon: const Icon(Icons.close_rounded, size: 18),
                      onPressed: () {
                        _controller.clear();
                        widget.onQueryChanged('');
                      },
                    )
                  : null,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(AppRadius.input),
                borderSide: BorderSide(color: scheme.outlineVariant),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(AppRadius.input),
                borderSide: BorderSide(color: scheme.outlineVariant),
              ),
            ),
          ),
          const SizedBox(height: AppSpace.xs),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: _capacities.map((({String? value, String label}) item) {
                final bool selected = widget.selectedCapacity == item.value;
                return Padding(
                  padding: const EdgeInsetsDirectional.only(end: AppSpace.xs),
                  child: ChoiceChip(
                    visualDensity: VisualDensity.compact,
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    label: Text(
                      item.label,
                      style: textTheme.labelMedium?.copyWith(
                        color: selected
                            ? scheme.onPrimaryContainer
                            : scheme.onSurface,
                        fontWeight:
                            selected ? FontWeight.w700 : FontWeight.w500,
                      ),
                    ),
                    selected: selected,
                    onSelected: (_) => widget.onCapacityChanged(item.value),
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }
}
