import 'package:flutter/material.dart';
import '../services/maps_service.dart';

/// Semantic transit color roles beyond standard Material [ColorScheme].
@immutable
class TransitColors extends ThemeExtension<TransitColors> {
  final Color walk;
  final Color transfer;
  final Color boardStart;
  final Color alightEnd;
  final Color mapOverlay;
  final Color mapOverlayBorder;
  final Color shimmerBase;
  final Color shimmerHighlight;
  final List<Color> lineFallbacks;

  const TransitColors({
    required this.walk,
    required this.transfer,
    required this.boardStart,
    required this.alightEnd,
    required this.mapOverlay,
    required this.mapOverlayBorder,
    required this.shimmerBase,
    required this.shimmerHighlight,
    required this.lineFallbacks,
  });

  static const List<Color> _defaultLineFallbacks = <Color>[
    Color(0xFF1976D2),
    Color(0xFF2E7D32),
    Color(0xFFC62828),
    Color(0xFFEF6C00),
    Color(0xFF6A1B9A),
  ];

  static const TransitColors light = TransitColors(
    walk: Color(0xFF2563EB),
    transfer: Color(0xFFC2410C),
    boardStart: Color(0xFF0E7C66),
    alightEnd: Color(0xFFC62828),
    mapOverlay: Color(0xF0FFFFFF), // White @ 0.94 alpha
    mapOverlayBorder: Color(0xFFCBD5E1),
    shimmerBase: Color(0xFFE6EBF2),
    shimmerHighlight: Color(0xFFF6F8FB),
    lineFallbacks: _defaultLineFallbacks,
  );

  static const TransitColors dark = TransitColors(
    walk: Color(0xFF7AA7FF),
    transfer: Color(0xFFFDBA74),
    boardStart: Color(0xFF4FD1B0),
    alightEnd: Color(0xFFFF8A80),
    mapOverlay: Color(0xF0111827), // #111827 @ 0.94 alpha
    mapOverlayBorder: Color(0xFF334155),
    shimmerBase: Color(0xFF1A2333),
    shimmerHighlight: Color(0xFF263247),
    lineFallbacks: _defaultLineFallbacks,
  );

  static TransitColors of(BuildContext context) {
    return Theme.of(context).extension<TransitColors>() ??
        (Theme.of(context).brightness == Brightness.dark ? dark : light);
  }

  /// Resolves a Firestore hex `routeColor` with deterministic fallback.
  Color lineColor(String hex, [int index = 0]) {
    final Color fallback =
        lineFallbacks[index.abs() % lineFallbacks.length];
    return MapsService.parseHexColor(hex, fallback: fallback);
  }

  /// Returns whichever of dark ink (`#0B1220`) or white yields higher
  /// WCAG contrast ratio against [background].
  Color onLineColor(Color background) {
    const Color darkInk = Color(0xFF0B1220);
    final double bgL = background.computeLuminance();
    final double whiteContrast = (1.0 + 0.05) / (bgL + 0.05);
    final double darkContrast =
        (bgL + 0.05) / (darkInk.computeLuminance() + 0.05);
    return darkContrast >= whiteContrast ? darkInk : Colors.white;
  }

  @override
  TransitColors copyWith({
    Color? walk,
    Color? transfer,
    Color? boardStart,
    Color? alightEnd,
    Color? mapOverlay,
    Color? mapOverlayBorder,
    Color? shimmerBase,
    Color? shimmerHighlight,
    List<Color>? lineFallbacks,
  }) {
    return TransitColors(
      walk: walk ?? this.walk,
      transfer: transfer ?? this.transfer,
      boardStart: boardStart ?? this.boardStart,
      alightEnd: alightEnd ?? this.alightEnd,
      mapOverlay: mapOverlay ?? this.mapOverlay,
      mapOverlayBorder: mapOverlayBorder ?? this.mapOverlayBorder,
      shimmerBase: shimmerBase ?? this.shimmerBase,
      shimmerHighlight: shimmerHighlight ?? this.shimmerHighlight,
      lineFallbacks: lineFallbacks ?? this.lineFallbacks,
    );
  }

  @override
  TransitColors lerp(covariant ThemeExtension<TransitColors>? other, double t) {
    if (other is! TransitColors) return this;
    return TransitColors(
      walk: Color.lerp(walk, other.walk, t) ?? walk,
      transfer: Color.lerp(transfer, other.transfer, t) ?? transfer,
      boardStart: Color.lerp(boardStart, other.boardStart, t) ?? boardStart,
      alightEnd: Color.lerp(alightEnd, other.alightEnd, t) ?? alightEnd,
      mapOverlay: Color.lerp(mapOverlay, other.mapOverlay, t) ?? mapOverlay,
      mapOverlayBorder:
          Color.lerp(mapOverlayBorder, other.mapOverlayBorder, t) ??
              mapOverlayBorder,
      shimmerBase:
          Color.lerp(shimmerBase, other.shimmerBase, t) ?? shimmerBase,
      shimmerHighlight:
          Color.lerp(shimmerHighlight, other.shimmerHighlight, t) ??
              shimmerHighlight,
      lineFallbacks: t < 0.5 ? lineFallbacks : other.lineFallbacks,
    );
  }
}
