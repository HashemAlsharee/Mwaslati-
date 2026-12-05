import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import '../../theme/app_tokens.dart';
import 'map_overlay_card.dart';

/// Shared map layer controller toggling between official normal Google Maps
/// and hybrid satellite view with street & place labels.
class BusMapTypeController {
  static final ValueNotifier<MapType> notifier =
      ValueNotifier<MapType>(MapType.normal);

  static void toggle([ValueNotifier<MapType>? target]) {
    final ValueNotifier<MapType> effective = target ?? notifier;
    effective.value = effective.value == MapType.normal
        ? MapType.hybrid
        : MapType.normal;
  }

  static void reset() {
    notifier.value = MapType.normal;
  }
}

/// Floating RTL-safe map layers toggle button switching between
/// [MapType.normal] and [MapType.hybrid].
class MapTypeToggleButton extends StatelessWidget {
  final ValueNotifier<MapType>? controller;

  const MapTypeToggleButton({super.key, this.controller});

  @override
  Widget build(BuildContext context) {
    final ValueNotifier<MapType> effective =
        controller ?? BusMapTypeController.notifier;
    final ColorScheme scheme = Theme.of(context).colorScheme;

    return ValueListenableBuilder<MapType>(
      valueListenable: effective,
      builder: (BuildContext context, MapType mapType, Widget? _) {
        final bool isHybrid = mapType == MapType.hybrid;
        final String semanticLabel = isHybrid
            ? 'تبديل نوع الخريطة إلى الخريطة العادية'
            : 'تبديل نوع الخريطة إلى القمر الصناعي';
        final String tooltip =
            isHybrid ? 'عرض الخريطة العادية' : 'عرض القمر الصناعي';

        return MapOverlayCard(
          borderRadius: AppRadius.pill,
          padding: EdgeInsets.zero,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: isHybrid ? scheme.primaryContainer : Colors.transparent,
              shape: BoxShape.circle,
            ),
            child: Semantics(
              button: true,
              label: semanticLabel,
              excludeSemantics: true,
              child: IconButton(
                constraints: const BoxConstraints(
                  minWidth: 48,
                  minHeight: 48,
                ),
                tooltip: tooltip,
                onPressed: () => BusMapTypeController.toggle(effective),
                icon: Icon(
                  isHybrid ? Icons.layers_rounded : Icons.layers_outlined,
                  color:
                      isHybrid ? scheme.onPrimaryContainer : scheme.primary,
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
