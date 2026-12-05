import 'package:flutter/material.dart';
import '../../../core/models/models.dart';
import '../../../core/services/maps_service.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/theme/transit_colors.dart';
import '../../../core/widgets/ui/line_badge.dart';
import '../../../core/widgets/ui/status_pill.dart';
import '../state/admin_dashboard_controller.dart';
import '../widgets/module_header.dart';
import '../widgets/route_direction_editor_dialog.dart';
import 'cities_module.dart' show AdminNotifyCallback;

/// Module 3: Route Directions (`GO` / `BACK`) management (`route_directions` collection).
class RouteDirectionsModule extends StatelessWidget {
  final AdminDashboardController controller;
  final AdminNotifyCallback onNotify;

  const RouteDirectionsModule({
    super.key,
    required this.controller,
    required this.onNotify,
  });

  Future<void> _openRouteDirectionEditor(
    BuildContext context, {
    RouteDirectionModel? existing,
  }) async {
    final RouteDirectionModel? saved =
        await showDialog<RouteDirectionModel>(
      context: context,
      builder: (_) => RouteDirectionEditorDialog(
        existing: existing,
        busLines: controller.busLines,
        cities: controller.cities,
        landmarks: controller.landmarks,
        allDirections: controller.routeDirections,
        currentVersionId: controller.currentVersionId,
        adminUid: controller.adminUid,
      ),
    );

    if (saved != null) {
      await controller.saveRouteDirection(saved);
      onNotify(
        'تم حفظ مسار الاتجاه (${saved.displayNameAr}) وتحديث encodedPolyline بنجاح',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final TextTheme textTheme = Theme.of(context).textTheme;
    final TransitColors transit = TransitColors.of(context);
    final List<RouteDirectionModel> filtered = controller.filteredDirections;
    final Map<String, BusLineModel> lineById = controller.lineById;
    final Map<String, LandmarkModel> landmarkById = controller.landmarkById;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        AdminModuleHeader(
          title:
              'إدارة مسارات الاتجاهات ومحرر الخريطة (RouteDirections Module - مجموعة route_directions)',
          subtitle:
              'إدارة مسارات الذهاب (GO) والعودة (BACK)، المحطات المرتبطة (landmarkIds[])، والتسعيرة، ورسم المسار (encodedPolyline)',
          actionLabel: 'إضافة مسار اتجاه جديد (GO / BACK)',
          onAction: () => _openRouteDirectionEditor(context),
        ),
        const SizedBox(height: AppSpace.md),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: <Widget>[
              Padding(
                padding: const EdgeInsetsDirectional.only(end: 6),
                child: ChoiceChip(
                  label: Text(
                    'كل الخطوط (${controller.routeDirections.length})',
                  ),
                  selected: controller.selectedLineFilterForDirections == null,
                  onSelected: (_) => controller.setDirectionLineFilter(null),
                ),
              ),
              ...controller.busLines.map((BusLineModel line) {
                final bool selected =
                    controller.selectedLineFilterForDirections == line.lineId;
                final Color c = MapsService.parseHexColor(line.routeColor);
                return Padding(
                  padding: const EdgeInsetsDirectional.only(end: 6),
                  child: ChoiceChip(
                    label: Text(
                      '${line.lineCode} - ${line.nameAr}',
                      style: textTheme.labelMedium?.copyWith(
                        color: selected
                            ? transit.onLineColor(c)
                            : scheme.onSurface,
                      ),
                    ),
                    selectedColor: c,
                    selected: selected,
                    onSelected: (bool val) {
                      controller.setDirectionLineFilter(val ? line.lineId : null);
                    },
                  ),
                );
              }),
            ],
          ),
        ),
        const SizedBox(height: AppSpace.md),
        ...filtered.map((RouteDirectionModel dir) {
          final BusLineModel? line = lineById[dir.lineId];
          final Color color =
              MapsService.parseHexColor(line?.routeColor ?? '#1976D2');
          final bool isActive = dir.status == RecordStatus.ACTIVE;
          final bool isGo = dir.direction == DirectionType.GO;
          final String startName =
              landmarkById[dir.startLandmarkId]?.nameAr ?? dir.startLandmarkId;
          final String endName =
              landmarkById[dir.endLandmarkId]?.nameAr ?? dir.endLandmarkId;

          return Card(
            margin: const EdgeInsetsDirectional.only(bottom: AppSpace.sm),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppRadius.card),
              side: BorderSide(color: color.withValues(alpha: 0.35)),
            ),
            child: Padding(
              padding: const EdgeInsetsDirectional.all(AppSpace.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: <Widget>[
                      Expanded(
                        child: Wrap(
                          spacing: AppSpace.sm,
                          runSpacing: AppSpace.xs,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: <Widget>[
                            LineBadge(
                              lineCode: line?.lineCode ?? dir.lineId,
                              color: color,
                              compact: true,
                            ),
                            Container(
                              padding: const EdgeInsetsDirectional.symmetric(
                                horizontal: AppSpace.sm,
                                vertical: AppSpace.xs,
                              ),
                              decoration: BoxDecoration(
                                color: isGo
                                    ? scheme.primaryContainer
                                    : scheme.secondaryContainer,
                                borderRadius:
                                    BorderRadius.circular(AppRadius.chip),
                              ),
                              child: Text(
                                isGo ? 'ذهاب (GO)' : 'عودة (BACK)',
                                style: textTheme.labelSmall?.copyWith(
                                  color: isGo
                                      ? scheme.onPrimaryContainer
                                      : scheme.onSecondaryContainer,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            StatusPill(status: dir.status),
                          ],
                        ),
                      ),
                      IconButton(
                        icon: Icon(Icons.map_outlined, color: scheme.primary),
                        tooltip: 'تعديل المسار والمحطات على الخريطة التفاعلية',
                        onPressed: () =>
                            _openRouteDirectionEditor(context, existing: dir),
                      ),
                      IconButton(
                        icon: Icon(
                          isActive
                              ? Icons.archive_outlined
                              : Icons.restore_rounded,
                          color: isActive ? Colors.orange : Colors.green,
                        ),
                        tooltip:
                            isActive ? 'أرشفة الاتجاه' : 'استعادة الاتجاه',
                        onPressed: () async {
                          final RecordStatus nextStatus = isActive
                              ? RecordStatus.ARCHIVED
                              : RecordStatus.ACTIVE;
                          await controller.updateRouteDirectionStatus(
                            dir.directionId,
                            nextStatus,
                          );
                          onNotify(
                            'تم تحديث حالة ${dir.directionId} إلى ${nextStatus.toFirestore()}',
                          );
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpace.xs),
                  Text(
                    dir.displayNameAr,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.titleSmall?.copyWith(
                      color: scheme.onSurface,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: AppSpace.sm),
                  Wrap(
                    spacing: AppSpace.lg,
                    runSpacing: AppSpace.xs,
                    children: <Widget>[
                      Text(
                        'البداية: $startName ← النهاية: $endName',
                        style: textTheme.bodySmall?.copyWith(
                          color: scheme.onSurface,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        'عدد المحطات: ${dir.landmarkIds.length}',
                        style: textTheme.bodySmall
                            ?.copyWith(color: scheme.onSurfaceVariant)
                            .tabular,
                      ),
                      Text(
                        'المسافة: ${dir.distanceKm.toStringAsFixed(2)} كم',
                        style: textTheme.bodySmall
                            ?.copyWith(color: scheme.onSurfaceVariant)
                            .tabular,
                      ),
                      Text(
                        'سعة الباص: ${PassengerCapacityFormatter.format(dir.passengerCapacity)}',
                        style: textTheme.bodySmall
                            ?.copyWith(color: scheme.onSurfaceVariant)
                            .tabular,
                      ),
                      Text(
                        'التسعيرة: ${dir.fare.amount} ${dir.fare.currency}',
                        style: textTheme.bodySmall
                            ?.copyWith(
                              color: scheme.tertiary,
                              fontWeight: FontWeight.w700,
                            )
                            .tabular,
                      ),
                      Text(
                        'نقاط Polyline: ${dir.decodedPolyline.length} نقطة',
                        style: textTheme.bodySmall
                            ?.copyWith(color: scheme.onSurfaceVariant)
                            .tabular,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }
}
