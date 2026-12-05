import 'package:flutter/material.dart';

/// Spacing rhythm tokens (4/8dp scale).
abstract final class AppSpace {
  static const double xs = 4.0;
  static const double sm = 8.0;
  static const double md = 12.0;
  static const double lg = 16.0;
  static const double xl = 24.0;
  static const double xxl = 32.0;
  static const double xxxl = 48.0;
}

/// Corner radius tokens across all surfaces.
abstract final class AppRadius {
  static const double chip = 8.0;
  static const double input = 12.0;
  static const double card = 16.0;
  static const double sheet = 28.0;
  static const double pill = 999.0;
}

/// Tonal elevation tokens (Material 3 surfaceTint / flat borders).
abstract final class AppElevation {
  static const double flat = 0.0;
  static const double raised = 1.0;
  static const double overlay = 3.0;
}

/// Motion timing tokens. Exits run at ~70% of entrance durations.
abstract final class AppDurations {
  static const Duration press = Duration(milliseconds: 120);
  static const Duration state = Duration(milliseconds: 200);
  static const Duration sheet = Duration(milliseconds: 300);
  static const Duration focal = Duration(milliseconds: 450);
  static const Duration shimmer = Duration(milliseconds: 1200);
}

/// Decelerating entrance and clean exit curves (no elastic/bounce).
abstract final class AppCurves {
  static const Curve enter = Cubic(0.16, 1.0, 0.3, 1.0);
  static const Curve exit = Curves.easeInCubic;
}

/// Single soft shadow reserved exclusively for floating map overlays.
const List<BoxShadow> kMapOverlayShadow = <BoxShadow>[
  BoxShadow(
    color: Color(0x1F0F172A),
    blurRadius: 16,
    offset: Offset(0, 4),
  ),
];
