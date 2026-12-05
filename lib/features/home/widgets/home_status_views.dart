import 'package:flutter/material.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/main_navigation.dart';
import '../../../core/widgets/ui/skeleton.dart';
import '../../../core/widgets/ui/state_views.dart';

/// Skeleton loading list displayed inside [NearbyLinesSheet] while location
/// and nearby bus lines load (keeping the map immediately interactive behind).
class HomeLoadingSheetList extends StatelessWidget {
  final ScrollController scrollController;

  const HomeLoadingSheetList({
    super.key,
    required this.scrollController,
  });

  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      controller: scrollController,
      padding: const EdgeInsetsDirectional.symmetric(vertical: AppSpace.sm),
      itemCount: 3,
      itemBuilder: (BuildContext context, int index) {
        return const BusLineCardSkeleton();
      },
    );
  }
}

/// Inline sheet error state displaying clear Arabic cause + retry/fallback actions.
class HomeErrorSheetView extends StatelessWidget {
  final ScrollController scrollController;
  final String message;
  final VoidCallback onRetry;
  final VoidCallback onDismiss;

  const HomeErrorSheetView({
    super.key,
    required this.scrollController,
    required this.message,
    required this.onRetry,
    required this.onDismiss,
  });

  @override
  Widget build(BuildContext context) {
    final bool isNoNearby = message.contains('لا توجد باصات');

    return ListView(
      controller: scrollController,
      padding: const EdgeInsetsDirectional.only(bottom: AppSpace.lg),
      children: [
        ErrorStateView(
          compact: true,
          icon: isNoNearby
              ? Icons.directions_bus_outlined
              : Icons.location_off_outlined,
          title: message,
          subtitle: isNoNearby
              ? 'يمكنك إعادة المحاولة أو فتح مخطط الرحلات للبحث عن خط لموجهتك.'
              : 'تأكد من تفعيل خدمة الموقع والإنترنت ثم حاول مرة أخرى.',
          primaryLabel: 'إعادة المحاولة',
          onPrimary: onRetry,
          secondaryLabel: isNoNearby ? 'افتح مخطط الرحلات' : 'إغلاق',
          onSecondary: isNoNearby
              ? () {
                  if (!MainNavigation.maybeSwitchTab(context, 1)) {
                    onDismiss();
                  }
                }
              : onDismiss,
        ),
      ],
    );
  }
}

/// Empty state rendered inside [NearbyLinesSheet] if an error banner was dismissed
/// or the list of nearby lines is empty in ready state.
class HomeEmptySheetView extends StatelessWidget {
  final ScrollController scrollController;
  final VoidCallback onRetry;

  const HomeEmptySheetView({
    super.key,
    required this.scrollController,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    return ListView(
      controller: scrollController,
      padding: const EdgeInsetsDirectional.only(bottom: AppSpace.lg),
      children: [
        EmptyStateView(
          compact: true,
          icon: Icons.alt_route_rounded,
          title: 'لا توجد خطوط قريبة حالياً',
          subtitle: 'اسحب الخريطة أو استخدم مخطط الرحلات لتحديد نقطة انطلاق أخرى.',
          actionLabel: 'افتح مخطط الرحلات',
          onAction: () {
            if (!MainNavigation.maybeSwitchTab(context, 1)) {
              onRetry();
            }
          },
        ),
      ],
    );
  }
}
