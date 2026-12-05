import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import '../../../core/models/models.dart';
import '../../../core/services/route_engine.dart';
import '../../../core/theme/app_motion.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/geo_math.dart';
import '../../../core/widgets/trip_details_widget.dart';
import 'timeline_step.dart';
import 'trip_summary_header.dart';

/// Builds ordered timeline steps from a [RouteResult] using pure geospatial math.
List<TimelineStepData> buildTransitTimelineSteps({
  required RouteResult result,
  LatLng? startLocation,
  LatLng? endLocation,
  required String fromLabel,
  required String toLabel,
}) {
  if (result.status == 'walking') {
    return <TimelineStepData>[
      TimelineStepData(
        type: TimelineStepType.origin,
        title: 'نقطة الانطلاق',
        subtitle: fromLabel,
      ),
      TimelineStepData(
        type: TimelineStepType.walk,
        title: 'مشي مباشر',
        subtitle: 'المسافة قصيرة ضمن نطاق المشي، يمكنك المشي مباشرة إلى وجهتك.',
        distanceMeters: result.totalDistanceMeters,
        estimatedMinutes: result.totalEstimatedMinutes,
      ),
      TimelineStepData(
        type: TimelineStepType.arrive,
        title: 'الوصول إلى الوجهة',
        subtitle: toLabel,
      ),
    ];
  }

  if (result.status != 'success' || result.segments.isEmpty) {
    return const <TimelineStepData>[];
  }

  final List<RouteSegment> segments = result.segments;
  final List<TimelineStepData> steps = <TimelineStepData>[
    TimelineStepData(
      type: TimelineStepType.origin,
      title: 'نقطة الانطلاق',
      subtitle:
          fromLabel.isNotEmpty ? fromLabel : segments.first.startLandmarkName,
    ),
  ];

  if (startLocation != null) {
    final double walkToBoardDist = GeoMath.haversineMeters(
      startLocation.latitude,
      startLocation.longitude,
      segments.first.startPoint.latitude,
      segments.first.startPoint.longitude,
    );
    if (walkToBoardDist > 10) {
      steps.add(
        TimelineStepData(
          type: TimelineStepType.walk,
          title: 'امشِ إلى نقطة الصعود (${segments.first.startLandmarkName})',
          subtitle: segments.first.startLandmarkName,
          distanceMeters: walkToBoardDist,
        ),
      );
    }
  }

  for (int i = 0; i < segments.length; i++) {
    final RouteSegment seg = segments[i];
    steps.add(
      TimelineStepData(
        type: TimelineStepType.boardAndRide,
        title: seg.displayNameAr.isNotEmpty ? seg.displayNameAr : seg.busLineName,
        subtitle: seg.lineCode,
        distanceMeters: seg.distanceMeters,
        estimatedMinutes: seg.estimatedMinutes,
        segment: seg,
        segmentIndex: i,
      ),
    );

    if (i < segments.length - 1) {
      final RouteSegment nextSeg = segments[i + 1];
      final double transferWalkDist = GeoMath.haversineMeters(
        seg.endPoint.latitude,
        seg.endPoint.longitude,
        nextSeg.startPoint.latitude,
        nextSeg.startPoint.longitude,
      );
      steps.add(
        TimelineStepData(
          type: TimelineStepType.transfer,
          title:
              'نقطة تحويل: انزل عند (${seg.endLandmarkName}) وانتقل إلى باص (${nextSeg.lineCode})',
          subtitle: seg.endLandmarkName,
          nextLineCode: nextSeg.lineCode,
          distanceMeters: transferWalkDist,
        ),
      );
    }
  }

  if (endLocation != null) {
    final double walkFromDropoffDist = GeoMath.haversineMeters(
      segments.last.endPoint.latitude,
      segments.last.endPoint.longitude,
      endLocation.latitude,
      endLocation.longitude,
    );
    if (walkFromDropoffDist > 10) {
      steps.add(
        TimelineStepData(
          type: TimelineStepType.walk,
          title: 'امشِ إلى الوجهة النهائية',
          subtitle:
              toLabel.isNotEmpty ? toLabel : segments.last.endLandmarkName,
          distanceMeters: walkFromDropoffDist,
        ),
      );
    }
  }

  steps.add(
    TimelineStepData(
      type: TimelineStepType.arrive,
      title: 'الوصول إلى الوجهة',
      subtitle: toLabel.isNotEmpty ? toLabel : segments.last.endLandmarkName,
    ),
  );

  return steps;
}

/// Complete trip summary header + staggered step-by-step vertical timeline.
class TransitTimeline extends StatefulWidget {
  final RouteResult result;
  final LatLng? startLocation;
  final LatLng? endLocation;
  final String fromLabel;
  final String toLabel;
  final List<LandmarkDistanceInfo> Function(RouteSegment segment)? stopsBuilder;
  final RouteDirectionModel? Function(RouteSegment segment)? directionBuilder;
  final ValueChanged<LandmarkModel>? onLandmarkTap;

  const TransitTimeline({
    super.key,
    required this.result,
    this.startLocation,
    this.endLocation,
    required this.fromLabel,
    required this.toLabel,
    this.stopsBuilder,
    this.directionBuilder,
    this.onLandmarkTap,
  });

  @override
  State<TransitTimeline> createState() => _TransitTimelineState();
}

class _TransitTimelineState extends State<TransitTimeline>
    with SingleTickerProviderStateMixin {
  late AnimationController _staggerController;
  late List<TimelineStepData> _steps;

  @override
  void initState() {
    super.initState();
    _steps = _computeSteps();
    _staggerController = AnimationController(
      vsync: this,
      duration: _totalDurationFor(_steps.length),
    );
  }

  List<TimelineStepData> _computeSteps() {
    return buildTransitTimelineSteps(
      result: widget.result,
      startLocation: widget.startLocation,
      endLocation: widget.endLocation,
      fromLabel: widget.fromLabel,
      toLabel: widget.toLabel,
    );
  }

  Duration _totalDurationFor(int stepCount) {
    final int staggerMs = math.max(0, stepCount - 1) * 40;
    return Duration(milliseconds: AppDurations.state.inMilliseconds + staggerMs);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (AppMotion.reduceMotion(context)) {
      _staggerController.value = 1.0;
    } else if (_staggerController.status == AnimationStatus.dismissed) {
      _staggerController.forward();
    }
  }

  @override
  void didUpdateWidget(covariant TransitTimeline oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.result != widget.result ||
        oldWidget.startLocation != widget.startLocation ||
        oldWidget.endLocation != widget.endLocation ||
        oldWidget.fromLabel != widget.fromLabel ||
        oldWidget.toLabel != widget.toLabel) {
      _steps = _computeSteps();
      _staggerController.duration = _totalDurationFor(_steps.length);
      if (AppMotion.reduceMotion(context)) {
        _staggerController.value = 1.0;
      } else {
        _staggerController.forward(from: 0.0);
      }
    }
  }

  @override
  void dispose() {
    _staggerController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool reduceMotion = AppMotion.reduceMotion(context);
    final int totalMs = math.max(1, _staggerController.duration?.inMilliseconds ?? 200);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TripSummaryHeader(result: widget.result),
        const SizedBox(height: AppSpace.md),
        for (int i = 0; i < _steps.length; i++)
          _buildAnimatedStep(
            step: _steps[i],
            index: i,
            reduceMotion: reduceMotion,
            totalMs: totalMs,
          ),
      ],
    );
  }

  Widget _buildAnimatedStep({
    required TimelineStepData step,
    required int index,
    required bool reduceMotion,
    required int totalMs,
  }) {
    final RouteSegment? segment = step.segment;
    final List<LandmarkDistanceInfo> stops = segment != null &&
            widget.stopsBuilder != null
        ? widget.stopsBuilder!(segment)
        : const <LandmarkDistanceInfo>[];
    final RouteDirectionModel? directionModel =
        segment != null && widget.directionBuilder != null
            ? widget.directionBuilder!(segment)
            : null;

    final Widget tile = TimelineStepTile(
      step: step,
      isFirst: index == 0,
      isLast: index == _steps.length - 1,
      stops: stops,
      routeDirection: directionModel,
      onLandmarkTap: widget.onLandmarkTap,
    );

    if (reduceMotion) return tile;

    final double begin = ((index * 40.0) / totalMs).clamp(0.0, 0.85);
    final double end =
        ((index * 40.0 + AppDurations.state.inMilliseconds) / totalMs)
            .clamp(begin + 0.05, 1.0);

    final Animation<double> fade = CurvedAnimation(
      parent: _staggerController,
      curve: Interval(begin, end, curve: AppCurves.enter),
    );
    final Animation<Offset> slide = Tween<Offset>(
      begin: const Offset(0, 0.08),
      end: Offset.zero,
    ).animate(fade);

    return FadeTransition(
      opacity: fade,
      child: SlideTransition(position: slide, child: tile),
    );
  }
}
