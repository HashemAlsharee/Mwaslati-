import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:busui/core/services/connectivity_service.dart';
import 'package:busui/core/theme/app_theme.dart';
import 'package:busui/features/connectivity/connectivity_screen.dart';

class _FakeConnectivityService implements ConnectivityService {
  final StreamController<bool> _controller = StreamController<bool>.broadcast();
  bool initialResult;

  _FakeConnectivityService({required this.initialResult});

  @override
  Stream<bool> get connectivityStream => _controller.stream;

  @override
  Future<bool> checkConnectivity() async {
    _controller.add(initialResult);
    return initialResult;
  }

  @override
  void startListening() {}

  @override
  void stopListening() {
    _controller.close();
  }

  @override
  void dispose() {
    stopListening();
  }

  void emitStatus(bool isConnected) {
    _controller.add(isConnected);
  }
}

void main() {
  group('ConnectivityService Tests', () {
    test('should create singleton instance', () {
      final service1 = ConnectivityService();
      final service2 = ConnectivityService();
      expect(service1, equals(service2));
    });

    test('should have connectivity stream', () {
      final service = ConnectivityService();
      expect(service.connectivityStream, isNotNull);
    });

    test('should have checkConnectivity method', () {
      final service = ConnectivityService();
      expect(service.checkConnectivity, isNotNull);
    });
  });

  group('ConnectivityScreen Widget Tests', () {
    testWidgets(
        'shows offline ErrorStateView and auto-continues when connectivityStream emits true',
        (WidgetTester tester) async {
      final _FakeConnectivityService fakeService = _FakeConnectivityService(
        initialResult: false,
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: ConnectivityScreen(
              connectivityService: fakeService,
              mainAppBuilder: (_) => const Scaffold(
                body: Center(child: Text('MAIN_APP_READY')),
              ),
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('يرجى التحقق من اتصال الإنترنت'), findsOneWidget);
      expect(find.text('إعادة المحاولة'), findsOneWidget);
      expect(find.text('MAIN_APP_READY'), findsNothing);

      fakeService.emitStatus(true);
      await tester.pumpAndSettle();

      expect(find.text('MAIN_APP_READY'), findsOneWidget);
      fakeService.dispose();
    });
  });
}
