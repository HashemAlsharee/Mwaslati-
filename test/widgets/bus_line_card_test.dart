import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:busui/core/models/models.dart';
import 'package:busui/core/repositories/transport_repository.dart';
import 'package:busui/core/services/database_seeder_service.dart';
import 'package:busui/core/services/firestore_service.dart';
import 'package:busui/core/services/local_favorites_service.dart';
import 'package:busui/core/theme/app_theme.dart';
import 'package:busui/core/widgets/transit/bus_line_card.dart';
import 'package:busui/core/widgets/transit/favorite_button.dart';
import 'package:busui/core/widgets/trip_details_widget.dart';
import 'package:busui/core/widgets/ui/skeleton.dart';
import 'package:busui/core/widgets/ui/state_views.dart';
import 'package:busui/features/home/state/home_controller.dart';
import 'package:busui/features/home/state/user_location_notifier.dart';
import 'package:busui/features/home/widgets/nearby_lines_sheet.dart';

class _FakeSeedRepo implements ITransportRepository {
  final SanaaSeedDataset dataset;

  _FakeSeedRepo(this.dataset);

  @override
  Future<bool> testConnection() async => true;

  @override
  Future<SettingsModel> getSettings({bool forceRefresh = false}) async =>
      dataset.settings;

  @override
  Future<List<BusRouteComposite>> getCompositeBusRoutes({
    String cityId = 'sanaa',
    bool forceRefresh = false,
  }) async =>
      dataset.composites;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _RebuildSpy extends StatelessWidget {
  final VoidCallback onBuild;
  final Widget child;

  const _RebuildSpy({required this.onBuild, required this.child});

  @override
  Widget build(BuildContext context) {
    onBuild();
    return child;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late BusLine sampleLine;
  late List<LandmarkDistanceInfo> sampleLandmarks;

  setUpAll(() {
    final SanaaSeedDataset dataset = DatabaseSeederService.buildSanaaDataset();
    final BusRouteComposite bidirectional = dataset.composites.firstWhere(
      (BusRouteComposite c) => c.hasBackDirection,
    );
    sampleLine = BusLine.fromComposite(bidirectional);
    sampleLandmarks = FirestoreService.getLandmarksWithDistances(
      sampleLine,
      'go',
      null,
    );
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await LocalFavoritesService.instance.clearFavorites();
  });

  Widget wrapRtl(Widget child, {ThemeData? theme}) {
    return MaterialApp(
      theme: theme ?? AppTheme.light,
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(body: child),
      ),
    );
  }

  group('FavoriteButton isolation', () {
    testWidgets('toggling favorite updates only FavoriteButton, not parent spy',
        (WidgetTester tester) async {
      int parentBuilds = 0;

      await tester.pumpWidget(
        wrapRtl(
          _RebuildSpy(
            onBuild: () => parentBuilds++,
            child: BusLineCard(
              key: ValueKey<String>(sampleLine.lineId),
              busLine: sampleLine,
              selectedDirection: 'go',
              isExpanded: false,
              landmarks: sampleLandmarks,
              onDirectionChanged: (_) {},
              onToggleExpand: () {},
              onShowOnMap: () {},
            ),
          ),
        ),
      );

      expect(parentBuilds, equals(1));
      expect(find.byIcon(Icons.favorite_border_rounded), findsOneWidget);
      expect(find.byIcon(Icons.favorite_rounded), findsNothing);

      await tester.tap(find.byType(FavoriteButton));
      await tester.pumpAndSettle();

      expect(
        LocalFavoritesService.instance.isFavorite(sampleLine.lineId),
        isTrue,
      );
      expect(find.byIcon(Icons.favorite_rounded), findsOneWidget);
      // Parent / BusLineCard did NOT rebuild when FavoriteButton toggled.
      expect(parentBuilds, equals(1));
    });
  });

  group('BusLineCard & TripDetailsWidget', () {
    testWidgets(
      'renders header metadata, switches directions, and expands stop rail on narrow 320px screen',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(320, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        String selectedDirection = 'go';
        bool isExpanded = false;
        LandmarkModel? tappedLandmark;

        await tester.pumpWidget(
          wrapRtl(
            StatefulBuilder(
              builder: (BuildContext context, StateSetter setState) {
                return SingleChildScrollView(
                  child: BusLineCard(
                    key: ValueKey<String>(sampleLine.lineId),
                    busLine: sampleLine,
                    selectedDirection: selectedDirection,
                    isExpanded: isExpanded,
                    isFocused: true,
                    landmarks: isExpanded
                        ? FirestoreService.getLandmarksWithDistances(
                            sampleLine,
                            selectedDirection,
                            null,
                          )
                        : const <LandmarkDistanceInfo>[],
                    onDirectionChanged: (String dir) {
                      setState(() {
                        selectedDirection = dir;
                      });
                    },
                    onToggleExpand: () {
                      setState(() {
                        isExpanded = !isExpanded;
                      });
                    },
                    onShowOnMap: () {},
                    onLandmarkTap: (LandmarkModel lm) {
                      tappedLandmark = lm;
                    },
                  ),
                );
              },
            ),
            theme: AppTheme.dark,
          ),
        );

        expect(tester.takeException(), isNull);
        expect(find.text(sampleLine.lineCode), findsOneWidget);
        expect(find.text(sampleLine.nameAr), findsOneWidget);
        expect(find.textContaining('سعة'), findsOneWidget);
        expect(find.textContaining('دقيقة'), findsNothing);
        expect(find.text('عرض في الخريطة'), findsOneWidget);
        expect(find.text('ذهاب'), findsOneWidget);
        expect(find.text('عودة'), findsOneWidget);
        expect(find.byType(TripDetailsWidget), findsNothing);

        await tester.tap(find.text('عودة'));
        await tester.pumpAndSettle();
        expect(selectedDirection, equals('back'));

        await tester.tap(find.byTooltip('عرض المحطات'));
        await tester.pumpAndSettle();
        expect(find.byType(TripDetailsWidget), findsOneWidget);
        expect(find.text('سعة الباص'), findsOneWidget);
        expect(find.text('أماكن المحطات والمعالم'), findsOneWidget);
        expect(find.text('البداية'), findsOneWidget);

        await tester.tap(find.text(sampleLine.landmarksBack.first.nameAr));
        await tester.pump();
        expect(
          tappedLandmark?.landmarkId,
          equals(sampleLine.landmarksBack.first.landmarkId),
        );
      },
    );

    testWidgets('shows اتجاه واحد and disables BACK for single-direction lines',
        (WidgetTester tester) async {
      final SanaaSeedDataset dataset = DatabaseSeederService.buildSanaaDataset();
      final BusRouteComposite oneWayComp = dataset.composites.firstWhere(
        (BusRouteComposite c) => !c.hasBackDirection,
      );
      final BusLine oneWayLine = BusLine.fromComposite(oneWayComp);
      String selectedDirection = 'go';

      await tester.pumpWidget(
        wrapRtl(
          BusLineCard(
            busLine: oneWayLine,
            selectedDirection: selectedDirection,
            isExpanded: false,
            landmarks: const <LandmarkDistanceInfo>[],
            onDirectionChanged: (String dir) {
              selectedDirection = dir;
            },
          ),
        ),
      );

      expect(find.text('ذهاب'), findsOneWidget);
      expect(find.text('اتجاه واحد'), findsOneWidget);
      expect(find.text('عودة'), findsNothing);
      await tester.tap(find.text('اتجاه واحد'));
      await tester.pump();
      expect(selectedDirection, equals('go'));
    });
  });

  group('NearbyLinesSheet status states', () {
    testWidgets(
        'renders skeletons on loading, ErrorStateView on error, EmptyStateView on dismiss, and BusLineCard list on ready',
        (WidgetTester tester) async {
      final SanaaSeedDataset dataset = DatabaseSeederService.buildSanaaDataset();
      final LatLng anchor =
          BusLine.fromComposite(dataset.composites.first).polyline.first;
      bool returnNullLocation = true;

      final HomeController controller = HomeController(
        repository: _FakeSeedRepo(dataset),
        fetchCurrentLocation: ({bool forceFresh = false}) async {
          if (returnNullLocation) return null;
          return Position(
            latitude: anchor.latitude,
            longitude: anchor.longitude,
            timestamp: DateTime(2026, 11, 14, 12),
            accuracy: 5,
            altitude: 0,
            heading: 0,
            speed: 0,
            speedAccuracy: 0,
            altitudeAccuracy: 0,
            headingAccuracy: 0,
          );
        },
        locationNotifier: UserLocationNotifier(
          streamFactory: () => const Stream<Position>.empty(),
        ),
      );
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        wrapRtl(
          ChangeNotifierProvider<HomeController>.value(
            value: controller,
            child: Stack(
              children: [
                NearbyLinesSheet(
                  onShowLineOnMap: (_, __, ___) {},
                  onDirectionChanged: (_, __, ___) async {},
                  onLandmarkTap: (_) {},
                ),
              ],
            ),
          ),
        ),
      );

      expect(find.byType(BusLineCardSkeleton), findsAtLeastNWidgets(2));

      await controller.initialize();
      await tester.pump();
      expect(find.byType(ErrorStateView), findsOneWidget);
      expect(find.text('عذرًا، فشل تحديد موقعك الحالي.'), findsOneWidget);
      expect(find.text('إعادة المحاولة'), findsOneWidget);

      await tester.ensureVisible(find.text('إغلاق'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('إغلاق'));
      await tester.pump();
      expect(find.byType(EmptyStateView), findsOneWidget);
      expect(find.text('افتح مخطط الرحلات'), findsOneWidget);

      returnNullLocation = false;
      await controller.initialize();
      await tester.pumpAndSettle();
      expect(find.byType(BusLineCard), findsWidgets);
    });
  });
}
