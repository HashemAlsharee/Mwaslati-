import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:busui/core/providers/theme_provider.dart';
import 'package:busui/core/services/database_seeder_service.dart';
import 'package:busui/core/services/firestore_service.dart';
import 'package:busui/core/services/local_favorites_service.dart';
import 'package:busui/core/theme/app_theme.dart';
import 'package:busui/core/widgets/main_navigation.dart';
import 'package:busui/core/widgets/transit/bus_line_card.dart';
import 'package:busui/features/favorites/favorites_screen.dart';
import 'package:busui/features/favorites/state/favorites_controller.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late List<BusLine> sampleLines;

  setUpAll(() {
    final SanaaSeedDataset dataset = DatabaseSeederService.buildSanaaDataset();
    sampleLines = dataset.composites
        .where((c) => c.primaryPolyline.isNotEmpty)
        .map(BusLine.fromComposite)
        .toList();
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await LocalFavoritesService.instance.clearFavorites();
  });

  FavoritesController makeController() {
    return FavoritesController(
      favoritesService: LocalFavoritesService.instance,
      fetchAllBusLines: () async => sampleLines,
      fetchCurrentLocation: () async => null,
    );
  }

  group('FavoritesController unit tests', () {
    test('loads only bus lines marked favorite in LocalFavoritesService',
        () async {
      final BusLine first = sampleLines[0];
      final BusLine second = sampleLines[1];
      await LocalFavoritesService.instance.addFavorite(first.lineId);
      await LocalFavoritesService.instance.addFavorite(second.lineId);

      final FavoritesController controller = makeController();
      await controller.initialize();

      expect(controller.isLoading, isFalse);
      expect(
        controller.favoriteBusLines.map((BusLine b) => b.lineId),
        equals(<String>[first.lineId, second.lineId]),
      );

      controller.dispose();
    });

    test(
        'removing an earlier favorite preserves expandedLineId and directionFor on subsequent lines',
        () async {
      final BusLine lineA = sampleLines[0];
      final BusLine lineB = sampleLines[1];
      await LocalFavoritesService.instance.addFavorite(lineA.lineId);
      await LocalFavoritesService.instance.addFavorite(lineB.lineId);

      final FavoritesController controller = makeController();
      await controller.initialize();

      controller.selectDirection(lineB.lineId, 'back');
      expect(controller.expandedLineId, equals(lineB.lineId));
      expect(controller.directionFor(lineB.lineId), equals('back'));

      await controller.removeFavorite(lineA);

      expect(
        controller.favoriteBusLines.map((BusLine b) => b.lineId),
        equals(<String>[lineB.lineId]),
      );
      expect(controller.expandedLineId, equals(lineB.lineId));
      expect(controller.directionFor(lineB.lineId), equals('back'));

      controller.dispose();
    });
  });

  group('FavoritesScreen widget tests', () {
    testWidgets(
        'renders EmptyStateView and switches to Home tab when CTA is tapped',
        (WidgetTester tester) async {
      int? switchedTo;
      final FavoritesController controller = makeController();
      await controller.initialize();

      await tester.pumpWidget(
        ChangeNotifierProvider<ThemeProvider>(
          create: (_) => ThemeProvider(),
          child: MaterialApp(
            theme: AppTheme.light,
            home: Directionality(
              textDirection: TextDirection.rtl,
              child: MainTabScope(
                currentIndex: 2,
                switchTab: (int index) => switchedTo = index,
                child: FavoritesScreen(controller: controller),
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('لا توجد خطوط في المفضلة'), findsOneWidget);
      expect(find.text('استكشف الخطوط القريبة'), findsOneWidget);

      await tester.tap(find.text('استكشف الخطوط القريبة'));
      await tester.pump();

      expect(switchedTo, equals(0));
      controller.dispose();
    });

    testWidgets(
        'renders BusLineCard keyed by lineId and supports swipe removal with undo',
        (WidgetTester tester) async {
      final BusLine lineA = sampleLines[0];
      final BusLine lineB = sampleLines[1];
      await LocalFavoritesService.instance.addFavorite(lineA.lineId);
      await LocalFavoritesService.instance.addFavorite(lineB.lineId);

      final FavoritesController controller = makeController();
      await controller.initialize();

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: FavoritesScreen(controller: controller),
          ),
        ),
      );
      await tester.pump();

      expect(
        find.byKey(ValueKey<String>(lineA.lineId)),
        findsOneWidget,
      );
      expect(
        find.byKey(ValueKey<String>(lineB.lineId)),
        findsOneWidget,
      );
      expect(find.byType(BusLineCard), findsNWidgets(2));

      // Swipe endToStart on RTL starts from left edge toward right or fling left/right depending on axis.
      await tester.fling(
        find.byKey(ValueKey<String>('dismiss_${lineA.lineId}')),
        const Offset(500, 0),
        1000,
      );
      await tester.pumpAndSettle();

      expect(
        LocalFavoritesService.instance.isFavorite(lineA.lineId),
        isFalse,
      );
      expect(
        find.byKey(ValueKey<String>(lineA.lineId)),
        findsNothing,
      );
      expect(find.text('تراجع'), findsOneWidget);

      await tester.tap(find.text('تراجع'));
      await tester.pumpAndSettle();

      expect(
        LocalFavoritesService.instance.isFavorite(lineA.lineId),
        isTrue,
      );
      expect(
        find.byKey(ValueKey<String>(lineA.lineId)),
        findsOneWidget,
      );

      controller.dispose();
    });
  });
}
