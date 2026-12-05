import 'package:flutter/material.dart';
import '../../theme/app_motion.dart';
import '../../theme/app_tokens.dart';
import '../../theme/transit_colors.dart';

/// Lightweight, reduced-motion-aware shimmer effect wrapped in [RepaintBoundary].
class Shimmer extends StatefulWidget {
  final Widget child;

  const Shimmer({
    super.key,
    required this.child,
  });

  @override
  State<Shimmer> createState() => _ShimmerState();
}

class _ShimmerState extends State<Shimmer> with SingleTickerProviderStateMixin {
  AnimationController? _controller;
  bool _reduceMotion = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final bool reduce = AppMotion.reduceMotion(context);
    if (reduce != _reduceMotion || _controller == null) {
      _reduceMotion = reduce;
      if (_reduceMotion) {
        _controller?.dispose();
        _controller = null;
      } else {
        _controller ??= AnimationController(
          vsync: this,
          duration: AppDurations.shimmer,
        )..repeat();
      }
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final TransitColors transit = TransitColors.of(context);
    if (_reduceMotion || _controller == null) {
      return RepaintBoundary(child: widget.child);
    }

    final TextDirection textDirection =
        Directionality.maybeOf(context) ?? TextDirection.rtl;

    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _controller!,
        child: widget.child,
        builder: (BuildContext context, Widget? child) {
          final double slide = (_controller!.value * 2.0) - 1.0;
          return ShaderMask(
            blendMode: BlendMode.srcATop,
            shaderCallback: (Rect bounds) {
              return LinearGradient(
                begin: AlignmentDirectional(-1.0 + slide, -0.2),
                end: AlignmentDirectional(1.0 + slide, 0.2),
                colors: <Color>[
                  transit.shimmerBase,
                  transit.shimmerHighlight,
                  transit.shimmerBase,
                ],
                stops: const <double>[0.1, 0.5, 0.9],
              ).createShader(bounds, textDirection: textDirection);
            },
            child: child,
          );
        },
      ),
    );
  }
}

/// Basic rectangular skeleton placeholder.
class SkeletonBox extends StatelessWidget {
  final double? width;
  final double height;
  final double borderRadius;

  const SkeletonBox({
    super.key,
    this.width,
    required this.height,
    this.borderRadius = AppRadius.chip,
  });

  @override
  Widget build(BuildContext context) {
    final TransitColors transit = TransitColors.of(context);
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: transit.shimmerBase,
        borderRadius: BorderRadius.circular(borderRadius),
      ),
    );
  }
}

/// Skeleton matching the collapsed 88dp bus line card layout.
class BusLineCardSkeleton extends StatelessWidget {
  const BusLineCardSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Shimmer(
      child: Container(
        height: 88,
        margin: const EdgeInsetsDirectional.symmetric(
          horizontal: AppSpace.lg,
          vertical: AppSpace.sm,
        ),
        padding: const EdgeInsetsDirectional.all(AppSpace.md),
        decoration: BoxDecoration(
          color: scheme.surface,
          borderRadius: BorderRadius.circular(AppRadius.card),
          border: Border.all(color: scheme.outlineVariant),
        ),
        child: const Row(
          children: [
            SkeletonBox(width: 68, height: 36, borderRadius: AppRadius.input),
            SizedBox(width: AppSpace.md),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  FractionallySizedBox(
                    widthFactor: 0.78,
                    child: SkeletonBox(height: 16),
                  ),
                  SizedBox(height: AppSpace.sm),
                  FractionallySizedBox(
                    widthFactor: 0.55,
                    child: SkeletonBox(height: 12),
                  ),
                ],
              ),
            ),
            SizedBox(width: AppSpace.sm),
            SkeletonBox(width: 36, height: 36, borderRadius: AppRadius.pill),
          ],
        ),
      ),
    );
  }
}

/// Skeleton matching a landmark suggestion row.
class LandmarkTileSkeleton extends StatelessWidget {
  const LandmarkTileSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return const Shimmer(
      child: Padding(
        padding: EdgeInsetsDirectional.symmetric(
          horizontal: AppSpace.md,
          vertical: AppSpace.sm,
        ),
        child: Row(
          children: [
            SkeletonBox(width: 36, height: 36, borderRadius: AppRadius.pill),
            SizedBox(width: AppSpace.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  FractionallySizedBox(
                    widthFactor: 0.75,
                    child: SkeletonBox(height: 14),
                  ),
                  SizedBox(height: AppSpace.xs),
                  FractionallySizedBox(
                    widthFactor: 0.50,
                    child: SkeletonBox(height: 10),
                  ),
                ],
              ),
            ),
            SkeletonBox(width: 48, height: 22, borderRadius: AppRadius.chip),
          ],
        ),
      ),
    );
  }
}

/// Skeleton matching a planned transit timeline.
class TimelineSkeleton extends StatelessWidget {
  const TimelineSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return const Shimmer(
      child: Padding(
        padding: EdgeInsetsDirectional.all(AppSpace.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SkeletonBox(width: 120, height: 28, borderRadius: AppRadius.input),
            SizedBox(height: AppSpace.md),
            Row(
              children: [
                Expanded(child: SkeletonBox(height: 64, borderRadius: AppRadius.input)),
                SizedBox(width: AppSpace.sm),
                Expanded(child: SkeletonBox(height: 64, borderRadius: AppRadius.input)),
                SizedBox(width: AppSpace.sm),
                Expanded(child: SkeletonBox(height: 64, borderRadius: AppRadius.input)),
              ],
            ),
            SizedBox(height: AppSpace.lg),
            SkeletonBox(height: 84, borderRadius: AppRadius.card),
            SizedBox(height: AppSpace.sm),
            SkeletonBox(height: 84, borderRadius: AppRadius.card),
          ],
        ),
      ),
    );
  }
}
