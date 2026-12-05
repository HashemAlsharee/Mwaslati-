import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import '../../../core/services/maps_service.dart';
import '../../../core/utils/geo_math.dart';

typedef PositionStreamFactory = Stream<Position> Function();
typedef NowProvider = DateTime Function();

/// Throttled GPS position notifier emitting only when the user moves at least
/// [minDistanceMeters] AND at least [minInterval] has elapsed since the last fix.
class UserLocationNotifier extends ValueNotifier<Position?> {
  final double minDistanceMeters;
  final Duration minInterval;
  final PositionStreamFactory _streamFactory;
  final NowProvider _now;

  StreamSubscription<Position>? _subscription;
  DateTime? _lastEmitTime;

  UserLocationNotifier({
    Position? initialPosition,
    this.minDistanceMeters = 10.0,
    this.minInterval = const Duration(seconds: 2),
    PositionStreamFactory? streamFactory,
    NowProvider? now,
  })  : _streamFactory = streamFactory ?? MapsService.getPositionStream,
        _now = now ?? DateTime.now,
        super(initialPosition) {
    if (initialPosition != null) {
      _lastEmitTime = _now();
    }
  }

  /// Sets an immediate initial/forced location without throttling.
  void updateNow(Position position, {DateTime? timestamp}) {
    _lastEmitTime = timestamp ?? _now();
    value = position;
  }

  /// Returns whether [candidate] satisfies both spatial and temporal throttles.
  bool shouldAccept(Position candidate, {DateTime? now}) {
    final Position? current = value;
    final DateTime? lastEmit = _lastEmitTime;
    if (current == null || lastEmit == null) {
      return true;
    }

    final Duration elapsed = (now ?? _now()).difference(lastEmit);
    if (elapsed < minInterval) {
      return false;
    }

    final double movedMeters = GeoMath.haversineMeters(
      current.latitude,
      current.longitude,
      candidate.latitude,
      candidate.longitude,
    );
    return movedMeters >= minDistanceMeters;
  }

  /// Feeds a candidate stream emission through the distance+time gate.
  void onCandidatePosition(Position candidate, {DateTime? now}) {
    final DateTime timestamp = now ?? _now();
    if (shouldAccept(candidate, now: timestamp)) {
      updateNow(candidate, timestamp: timestamp);
    }
  }

  void startListening({void Function(Object error)? onError}) {
    _subscription?.cancel();
    _subscription = _streamFactory().listen(
      (Position position) => onCandidatePosition(position),
      onError: onError ??
          (Object e) {
            debugPrint('Live location stream error: $e');
          },
    );
  }

  Future<void> stopListening() async {
    await _subscription?.cancel();
    _subscription = null;
  }

  @override
  void dispose() {
    _subscription?.cancel();
    _subscription = null;
    super.dispose();
  }
}
