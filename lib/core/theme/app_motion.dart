import 'package:flutter/widgets.dart';
import 'app_tokens.dart';

/// Reduced-motion-aware timing helpers.
/// Always resolves to [Duration.zero] when system "Remove animations" is enabled.
abstract final class AppMotion {
  static bool reduceMotion(BuildContext context) {
    return MediaQuery.maybeDisableAnimationsOf(context) ?? false;
  }

  static Duration duration(BuildContext context, Duration normal) {
    return reduceMotion(context) ? Duration.zero : normal;
  }

  static Duration press(BuildContext context) =>
      duration(context, AppDurations.press);

  static Duration state(BuildContext context) =>
      duration(context, AppDurations.state);

  static Duration sheet(BuildContext context) =>
      duration(context, AppDurations.sheet);

  static Duration focal(BuildContext context) =>
      duration(context, AppDurations.focal);
}
