import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:busui/core/theme/app_colors.dart';
import 'package:busui/core/theme/app_theme.dart';
import 'package:busui/core/theme/transit_colors.dart';

double _contrastRatio(Color fg, Color bg) {
  final double l1 = fg.computeLuminance();
  final double l2 = bg.computeLuminance();
  final double bright = max(l1, l2);
  final double dark = min(l1, l2);
  return (bright + 0.05) / (dark + 0.05);
}

void main() {
  group('Sanaa Night Transit WCAG Contrast & Theme Tests', () {
    void verifyScheme(ColorScheme scheme, String label) {
      final Map<String, (Color, Color)> textPairs = <String, (Color, Color)>{
        'onPrimary/primary': (scheme.onPrimary, scheme.primary),
        'onPrimaryContainer/primaryContainer': (
          scheme.onPrimaryContainer,
          scheme.primaryContainer,
        ),
        'onSecondary/secondary': (scheme.onSecondary, scheme.secondary),
        'onSecondaryContainer/secondaryContainer': (
          scheme.onSecondaryContainer,
          scheme.secondaryContainer,
        ),
        'onTertiary/tertiary': (scheme.onTertiary, scheme.tertiary),
        'onTertiaryContainer/tertiaryContainer': (
          scheme.onTertiaryContainer,
          scheme.tertiaryContainer,
        ),
        'onError/error': (scheme.onError, scheme.error),
        'onErrorContainer/errorContainer': (
          scheme.onErrorContainer,
          scheme.errorContainer,
        ),
        'onSurface/surface': (scheme.onSurface, scheme.surface),
        'onSurface/surfaceContainerLow': (
          scheme.onSurface,
          scheme.surfaceContainerLow,
        ),
        'onSurface/surfaceContainer': (
          scheme.onSurface,
          scheme.surfaceContainer,
        ),
        'onSurfaceVariant/surface': (
          scheme.onSurfaceVariant,
          scheme.surface,
        ),
        'onSurfaceVariant/surfaceContainerLow': (
          scheme.onSurfaceVariant,
          scheme.surfaceContainerLow,
        ),
        'onSurfaceVariant/surfaceContainer': (
          scheme.onSurfaceVariant,
          scheme.surfaceContainer,
        ),
      };

      for (final entry in textPairs.entries) {
        final (Color fg, Color bg) = entry.value;
        final double ratio = _contrastRatio(fg, bg);
        expect(
          ratio,
          greaterThanOrEqualTo(4.5),
          reason: '$label ${entry.key} contrast $ratio < 4.5',
        );
      }

      final double outlineContrast =
          _contrastRatio(scheme.outline, scheme.surface);
      expect(
        outlineContrast,
        greaterThanOrEqualTo(3.0),
        reason: '$label outline/surface contrast $outlineContrast < 3.0',
      );
    }

    test('Light ColorScheme meets >= 4.5:1 text and >= 3.0:1 outline WCAG AA',
        () {
      verifyScheme(AppColors.lightScheme, 'Light');
    });

    test('Dark ColorScheme meets >= 4.5:1 text and >= 3.0:1 outline WCAG AA',
        () {
      verifyScheme(AppColors.darkScheme, 'Dark');
    });

    test('Dark theme fixes black-on-black text bug', () {
      final ThemeData dark = AppTheme.dark;
      expect(dark.useMaterial3, isTrue);
      expect(dark.textTheme.bodyLarge?.color, isNot(equals(Colors.black)));
      expect(dark.textTheme.bodyMedium?.color, isNot(equals(Colors.black)));
      expect(
        _contrastRatio(
          dark.textTheme.bodyLarge!.color!,
          dark.colorScheme.surface,
        ),
        greaterThanOrEqualTo(4.5),
      );
    });

    test('TransitColors.onLineColor provides >= 4.5:1 contrast for line badges',
        () {
      final List<Color> sampleLineColors = <Color>[
        ...TransitColors.light.lineFallbacks,
        const Color(0xFFFFC107),
        const Color(0xFF0B2545),
        const Color(0xFF0E7C66),
      ];
      for (final Color bg in sampleLineColors) {
        final Color fg = TransitColors.light.onLineColor(bg);
        expect(_contrastRatio(fg, bg), greaterThanOrEqualTo(4.5));
      }
    });
  });
}
