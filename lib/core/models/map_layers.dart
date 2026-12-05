import 'package:flutter/foundation.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

/// Immutable snapshot of map overlays passed via [ValueListenable] to
/// [BusMapWidget], decoupling marker/polyline updates from sheet and search state.
@immutable
class MapLayers {
  final Set<Marker> markers;
  final Set<Polyline> polylines;

  const MapLayers({
    this.markers = const <Marker>{},
    this.polylines = const <Polyline>{},
  });

  static const MapLayers empty = MapLayers();

  MapLayers copyWith({
    Set<Marker>? markers,
    Set<Polyline>? polylines,
  }) {
    return MapLayers(
      markers: markers ?? this.markers,
      polylines: polylines ?? this.polylines,
    );
  }
}
