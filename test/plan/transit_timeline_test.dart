import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:busui/core/models/models.dart';
import 'package:busui/core/services/route_engine.dart';
import 'package:busui/core/theme/app_theme.dart';
import 'package:busui/core/widgets/trip_details_widget.dart';
import 'package:busui/features/plan/widgets/route_alternatives_bar.dart';
import 'package:busui/features/plan/widgets/timeline_step.dart';
import 'package:busui/features/plan/widgets/transit_timeline.dart';

RouteSegment _segment({
  required String busLineId,
  required String lineCode,
  required String startName,
  required String endName,
  required LatLng startPoint,
  required LatLng endPoint,
  String routeColor = '#1976D2',
  DirectionType direction = DirectionType.GO,
  double fareAmount = 100,
  double distanceMeters = 2400,
  int estimatedMinutes = 12,
}) {
  return RouteSegment(
    busLineId: busLineId,
    lineCode: lineCode,
    busLineName: 'خط $lineCode',
    routeColor: routeColor,
    directionId: '${busLineId}_${direction.toFirestore()}',
    direction: direction,
    displayNameAr: '$startName ← $endName',
    displayNameEn: 'Route $lineCode',
    startPoint: startPoint,
    endPoint: endPoint,
    startLandmarkId: 'start_$busLineId',
    endLandmarkId: 'end_$busLineId',
    startLandmarkName: startName,
    endLandmarkName: endName,
    distanceMeters: distanceMeters,
    distanceKm: distanceMeters / 1000,
    estimatedMinutes: estimatedMinutes,
    passengerCapacity: '14',
    fare: FareModel(amount: fareAmount, currency: 'YER'),
    segmentPolyline: <LatLng>[startPoint, endPoint],
  );
}

List<LandmarkDistanceInfo> _buildStops(int count) {
  final DateTime now = DateTime(2026, 11, 14, 12);
  return List<LandmarkDistanceInfo>.generate(count, (int i) {
    final LandmarkModel lm = LandmarkModel(
      landmarkId: 'stop_$i',
      cityId: 'sanaa',
      nameAr: 'محطة رقم ${i + 1}',
      nameEn: 'Stop ${i + 1}',
      category: LandmarkCategory.STATION,
      location: GeoPoint(15.35 + i * 0.002, 44.19),
      createdAt: now,
      updatedAt: now,
      createdBy: 'test',
      updatedBy: 'test',
    );
    return LandmarkDistanceInfo(
      landmark: lm,
      distanceMeters: (i + 1) * 120.0,
      formattedDistance: '${(i + 1) * 120} م',
    );
  });
}

void main() {
  Widget wrapRtl(Widget child, {ThemeData? theme}) {
    return MaterialApp(
      theme: theme ?? AppTheme.light,
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          body: SingleChildScrollView(
            padding: const EdgeInsetsDirectional.all(16),
            child: child,
          ),
        ),
      ),
    );
  }

  group('buildTransitTimelineSteps', () {
    test('builds origin, walk, arrive for walking-only route', () {
      const RouteResult walkingResult = RouteResult(
        routeId: 'walk_1',
        segments: <RouteSegment>[],
        totalDistanceMeters: 320,
        totalDistanceKm: 0.32,
        totalEstimatedMinutes: 4,
        totalFare: FareModel(amount: 0, currency: 'YER'),
        transferCount: 0,
        status: 'walking',
        message: 'مشي',
      );

      final List<TimelineStepData> steps = buildTransitTimelineSteps(
        result: walkingResult,
        fromLabel: 'سيتي مارت',
        toLabel: 'ميدان التحرير',
      );

      expect(
        steps.map((TimelineStepData s) => s.type).toList(),
        equals(<TimelineStepType>[
          TimelineStepType.origin,
          TimelineStepType.walk,
          TimelineStepType.arrive,
        ]),
      );
      expect(steps[1].title, equals('مشي مباشر'));
      expect(steps[1].distanceMeters, equals(320));
    });

    test('builds direct, 1-transfer, and 2-transfer steps with walk connectors', () {
      final RouteSegment seg1 = _segment(
        busLineId: 'line_1',
        lineCode: 'SAN-001',
        startName: 'جامعة صنعاء',
        endName: 'جولة الرويشان',
        startPoint: const LatLng(15.3520, 44.1910),
        endPoint: const LatLng(15.3600, 44.2000),
      );
      final RouteSegment seg2 = _segment(
        busLineId: 'line_2',
        lineCode: 'SAN-002',
        startName: 'جولة الرويشان',
        endName: 'باب اليمن',
        startPoint: const LatLng(15.3606, 44.2000),
        endPoint: const LatLng(15.3680, 44.2120),
        direction: DirectionType.BACK,
      );
      final RouteSegment seg3 = _segment(
        busLineId: 'line_3',
        lineCode: 'SAN-003',
        startName: 'باب اليمن',
        endName: 'السفارة الليبية',
        startPoint: const LatLng(15.3682, 44.2124),
        endPoint: const LatLng(15.3750, 44.2200),
      );

      // Direct (same coordinates as origin/dest -> no walk connectors needed).
      final RouteResult direct = RouteResult(
        routeId: 'direct_1',
        segments: <RouteSegment>[seg1],
        totalDistanceMeters: 2400,
        totalDistanceKm: 2.4,
        totalEstimatedMinutes: 12,
        totalFare: const FareModel(amount: 100, currency: 'YER'),
        transferCount: 0,
        status: 'success',
        message: 'ok',
      );
      final List<TimelineStepData> directSteps = buildTransitTimelineSteps(
        result: direct,
        startLocation: seg1.startPoint,
        endLocation: seg1.endPoint,
        fromLabel: 'جامعة صنعاء',
        toLabel: 'جولة الرويشان',
      );
      expect(
        directSteps.map((TimelineStepData s) => s.type).toList(),
        equals(<TimelineStepType>[
          TimelineStepType.origin,
          TimelineStepType.boardAndRide,
          TimelineStepType.arrive,
        ]),
      );

      // 1-transfer with walk from origin (>10m) and walk to dest (>10m).
      final RouteResult oneTransfer = RouteResult(
        routeId: 't1',
        segments: <RouteSegment>[seg1, seg2],
        totalDistanceMeters: 5200,
        totalDistanceKm: 5.2,
        totalEstimatedMinutes: 25,
        totalFare: const FareModel(amount: 200, currency: 'YER'),
        transferCount: 1,
        status: 'success',
        message: 'ok',
      );
      final List<TimelineStepData> oneTransferSteps = buildTransitTimelineSteps(
        result: oneTransfer,
        startLocation: const LatLng(15.3500, 44.1910), // ~220m south
        endLocation: const LatLng(15.3700, 44.2120), // ~220m north
        fromLabel: 'موقعي الحالي',
        toLabel: 'باب اليمن',
      );
      expect(
        oneTransferSteps.map((TimelineStepData s) => s.type).toList(),
        equals(<TimelineStepType>[
          TimelineStepType.origin,
          TimelineStepType.walk,
          TimelineStepType.boardAndRide,
          TimelineStepType.transfer,
          TimelineStepType.boardAndRide,
          TimelineStepType.walk,
          TimelineStepType.arrive,
        ]),
      );
      expect(oneTransferSteps[3].nextLineCode, equals('SAN-002'));

      // 2-transfer (3 segments).
      final RouteResult twoTransfer = RouteResult(
        routeId: 't2',
        segments: <RouteSegment>[seg1, seg2, seg3],
        totalDistanceMeters: 8000,
        totalDistanceKm: 8.0,
        totalEstimatedMinutes: 36,
        totalFare: const FareModel(amount: 300, currency: 'YER'),
        transferCount: 2,
        status: 'success',
        message: 'ok',
      );
      final List<TimelineStepData> twoTransferSteps = buildTransitTimelineSteps(
        result: twoTransfer,
        fromLabel: 'جامعة صنعاء',
        toLabel: 'السفارة الليبية',
      );
      expect(
        twoTransferSteps
            .where((TimelineStepData s) => s.type == TimelineStepType.transfer)
            .length,
        equals(2),
      );
      expect(
        twoTransferSteps
            .where((TimelineStepData s) => s.type == TimelineStepType.boardAndRide)
            .length,
        equals(3),
      );
    });
  });

  group('TransitTimeline & TripDetailsWidget Pass 2 widget tests', () {
    testWidgets(
        'renders direct TransitTimeline on 320px RTL Light without overflow and expands stops',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(320, 720);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final RouteSegment seg = _segment(
        busLineId: 'line_1',
        lineCode: 'SAN-015',
        startName: 'جامعة صنعاء',
        endName: 'باب اليمن',
        startPoint: const LatLng(15.352, 44.191),
        endPoint: const LatLng(15.368, 44.212),
      );
      final RouteResult result = RouteResult(
        routeId: 'r_direct',
        segments: <RouteSegment>[seg],
        totalDistanceMeters: 2400,
        totalDistanceKm: 2.4,
        totalEstimatedMinutes: 14,
        totalFare: const FareModel(amount: 100, currency: 'YER'),
        transferCount: 0,
        status: 'success',
        message: 'ok',
      );

      final List<LandmarkDistanceInfo> stops = _buildStops(4);

      await tester.pumpWidget(
        wrapRtl(
          TransitTimeline(
            result: result,
            fromLabel: 'جامعة صنعاء',
            toLabel: 'باب اليمن',
            stopsBuilder: (_) => stops,
          ),
          theme: AppTheme.light,
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('تفاصيل الرحلة'), findsOneWidget);
      expect(find.text('سعة الباص'), findsOneWidget);
      expect(find.text('14 راكب'), findsOneWidget);
      expect(find.text('سعة 14 راكب'), findsOneWidget);
      expect(find.textContaining('دقيقة'), findsNothing);
      expect(find.text('مباشر'), findsOneWidget);
      expect(find.text('SAN-015'), findsOneWidget);
      expect(find.text('عرض المحطات (4)'), findsOneWidget);

      await tester.ensureVisible(find.text('عرض المحطات (4)'));
      await tester.tap(find.text('عرض المحطات (4)'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byType(TripDetailsWidget), findsOneWidget);
      expect(find.text('محطة رقم 2'), findsOneWidget);
    });

    testWidgets('renders 1-transfer TransitTimeline cleanly in Dark mode',
        (WidgetTester tester) async {
      final RouteSegment seg1 = _segment(
        busLineId: 'line_1',
        lineCode: 'SAN-010',
        startName: 'سيتي مارت',
        endName: 'جولة مصعب',
        startPoint: const LatLng(15.352, 44.191),
        endPoint: const LatLng(15.360, 44.200),
      );
      final RouteSegment seg2 = _segment(
        busLineId: 'line_2',
        lineCode: 'SAN-022',
        startName: 'جولة مصعب',
        endName: 'السفارة الليبية',
        startPoint: const LatLng(15.3604, 44.2004),
        endPoint: const LatLng(15.372, 44.215),
        routeColor: '#2E7D32',
      );

      final RouteResult result = RouteResult(
        routeId: 'r_t1',
        segments: <RouteSegment>[seg1, seg2],
        totalDistanceMeters: 4800,
        totalDistanceKm: 4.8,
        totalEstimatedMinutes: 26,
        totalFare: const FareModel(amount: 200, currency: 'YER'),
        transferCount: 1,
        status: 'success',
        message: 'ok',
      );

      await tester.pumpWidget(
        wrapRtl(
          TransitTimeline(
            result: result,
            fromLabel: 'سيتي مارت',
            toLabel: 'السفارة الليبية',
          ),
          theme: AppTheme.dark,
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('1 تحويل'), findsOneWidget);
      expect(find.text('SAN-010'), findsOneWidget);
      expect(find.text('SAN-022'), findsOneWidget);
      expect(
        find.text(
          'نقطة تحويل: انزل عند (جولة مصعب) وانتقل إلى باص (SAN-022)',
        ),
        findsOneWidget,
      );
    });

    testWidgets(
        'TripDetailsWidget collapses > 8 stops and expands/collapses on tap',
        (WidgetTester tester) async {
      final List<LandmarkDistanceInfo> nineStops = _buildStops(9);

      await tester.pumpWidget(
        wrapRtl(
          TripDetailsWidget(
            landmarks: nineStops,
            color: const Color(0xFF1976D2),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      // First 3 visible, middle hidden, last 2 visible.
      expect(find.text('محطة رقم 1'), findsOneWidget);
      expect(find.text('محطة رقم 3'), findsOneWidget);
      expect(find.text('محطة رقم 5'), findsNothing);
      expect(find.text('محطة رقم 8'), findsOneWidget);
      expect(find.text('محطة رقم 9'), findsOneWidget);
      expect(find.text('عرض 4 محطات أخرى'), findsOneWidget);

      await tester.ensureVisible(find.text('عرض 4 محطات أخرى'));
      await tester.tap(find.text('عرض 4 محطات أخرى'));
      await tester.pumpAndSettle();

      expect(find.text('محطة رقم 5'), findsOneWidget);
      expect(find.text('طي المحطات الفرعية'), findsOneWidget);

      await tester.ensureVisible(find.text('طي المحطات الفرعية'));
      await tester.tap(find.text('طي المحطات الفرعية'));
      await tester.pumpAndSettle();
      expect(find.text('محطة رقم 5'), findsNothing);
      expect(find.text('عرض 4 محطات أخرى'), findsOneWidget);
    });

    testWidgets(
        'RouteAlternativesBar hides for single result and displays 2 or 3 smart options cleanly in 320px RTL Light & Dark',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(320, 720);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final RouteSegment seg1 = _segment(
        busLineId: 'l1',
        lineCode: 'SNA1',
        startName: 'التحرير',
        endName: 'المصباحي',
        startPoint: const LatLng(15.352, 44.191),
        endPoint: const LatLng(15.360, 44.200),
      );
      final RouteSegment seg2 = _segment(
        busLineId: 'l2',
        lineCode: 'SNA2',
        startName: 'المصباحي',
        endName: 'بيت بوس',
        startPoint: const LatLng(15.360, 44.200),
        endPoint: const LatLng(15.370, 44.210),
      );
      final RouteSegment seg3 = _segment(
        busLineId: 'l3',
        lineCode: 'SNA3',
        startName: 'التحرير',
        endName: 'حدة',
        startPoint: const LatLng(15.352, 44.191),
        endPoint: const LatLng(15.370, 44.210),
      );

      final List<RouteResult> threeAlts = <RouteResult>[
        RouteResult(
          routeId: 'r_fast',
          segments: <RouteSegment>[seg1, seg2],
          totalDistanceMeters: 3200,
          totalDistanceKm: 3.2,
          totalWalkingMeters: 180,
          totalFare: const FareModel(amount: 200, currency: 'YER'),
          transferCount: 1,
          status: 'success',
          categoryLabel: 'الأقرب والأسرع',
          message: 'fast',
        ),
        RouteResult(
          routeId: 'r_walk',
          segments: <RouteSegment>[seg1, seg3],
          totalDistanceMeters: 3600,
          totalDistanceKm: 3.6,
          totalWalkingMeters: 70,
          totalFare: const FareModel(amount: 200, currency: 'YER'),
          transferCount: 1,
          status: 'success',
          categoryLabel: 'الأقل مشياً',
          message: 'walk',
        ),
        RouteResult(
          routeId: 'r_easy',
          segments: <RouteSegment>[seg2, seg3],
          totalDistanceMeters: 4100,
          totalDistanceKm: 4.1,
          totalWalkingMeters: 140,
          totalFare: const FareModel(amount: 200, currency: 'YER'),
          transferCount: 1,
          status: 'success',
          categoryLabel: 'تبديل أسهل',
          message: 'easy',
        ),
      ];

      // 1. Single result -> renders nothing
      await tester.pumpWidget(
        wrapRtl(
          RouteAlternativesBar(
            alternatives: <RouteResult>[threeAlts.first],
            selectedIndex: 0,
            onSelect: (_) {},
          ),
          theme: AppTheme.light,
        ),
      );
      expect(find.textContaining('خيارات المسار المتاحة'), findsNothing);

      // 2. Two results -> renders (2)
      await tester.pumpWidget(
        wrapRtl(
          RouteAlternativesBar(
            alternatives: threeAlts.sublist(0, 2),
            selectedIndex: 0,
            onSelect: (_) {},
          ),
          theme: AppTheme.light,
        ),
      );
      expect(find.text('خيارات المسار المتاحة (2)'), findsOneWidget);
      expect(find.text('الأقرب والأسرع'), findsOneWidget);
      expect(find.text('الأقل مشياً'), findsOneWidget);
      expect(find.text('تبديل أسهل'), findsNothing);

      // 3. Three results in 320px Dark RTL -> switches selection on tap
      int selected = 0;
      await tester.pumpWidget(
        wrapRtl(
          StatefulBuilder(
            builder: (BuildContext context, StateSetter setState) {
              return RouteAlternativesBar(
                alternatives: threeAlts,
                selectedIndex: selected,
                onSelect: (int idx) {
                  setState(() => selected = idx);
                },
              );
            },
          ),
          theme: AppTheme.dark,
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('خيارات المسار المتاحة (3)'), findsOneWidget);
      expect(find.text('الأقرب والأسرع'), findsOneWidget);
      expect(find.text('الأقل مشياً'), findsOneWidget);
      expect(find.text('تبديل أسهل'), findsOneWidget);
      expect(find.textContaining('المسافة: 3.2 كم'), findsOneWidget);
      expect(find.textContaining('المسافة: 3.6 كم'), findsOneWidget);
      expect(find.textContaining('المسافة: 4.1 كم'), findsOneWidget);

      await tester.ensureVisible(find.text('الأقل مشياً'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('الأقل مشياً'));
      await tester.pumpAndSettle();
      expect(selected, equals(1));
    });
  });
}
