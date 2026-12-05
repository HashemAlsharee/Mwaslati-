import 'package:flutter/material.dart';
import '../../../core/models/models.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/trip_details_widget.dart';
import '../../../core/widgets/ui/status_pill.dart';
import '../state/admin_dashboard_controller.dart';
import '../widgets/landmark_editor_dialog.dart';
import '../widgets/module_header.dart';
import 'cities_module.dart' show AdminNotifyCallback;

/// Module 4: Independent Landmarks CRUD & Category filter (`landmarks` collection).
class LandmarksModule extends StatelessWidget {
  final AdminDashboardController controller;
  final AdminNotifyCallback onNotify;

  const LandmarksModule({
    super.key,
    required this.controller,
    required this.onNotify,
  });

  Future<void> _openLandmarkEditor(
    BuildContext context, {
    LandmarkModel? existing,
  }) async {
    final LandmarkModel? saved = await showDialog<LandmarkModel>(
      context: context,
      builder: (_) => LandmarkEditorDialog(
        existing: existing,
        cities: controller.cities,
        adminUid: controller.adminUid,
        nextLandmarkNumber: controller.landmarks.length + 1,
      ),
    );

    if (saved != null) {
      await controller.saveLandmark(saved);
      onNotify('تم حفظ المعلم (${saved.nameAr}) بنجاح');
    }
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final TextTheme textTheme = Theme.of(context).textTheme;
    final List<LandmarkModel> filtered = controller.filteredLandmarks;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        AdminModuleHeader(
          title:
              'إدارة المعالم والمواقف المستقلة (Landmarks Module - مجموعة landmarks)',
          subtitle:
              'إضافة وتعديل المعالم وتصنيفها (EDUCATION, HOSPITAL, MALL, STATION...) وتحديد موقعها الجغرافي على الخريطة',
          actionLabel: 'إضافة معلم جديد على الخريطة',
          onAction: () => _openLandmarkEditor(context),
        ),
        const SizedBox(height: AppSpace.md),
        TextField(
          onChanged: controller.setLandmarkSearchQuery,
          decoration: InputDecoration(
            hintText: 'ابحث عن معلم بالاسم العربي أو الإنجليزي أو المعرف...',
            prefixIcon: const Icon(Icons.search),
            isDense: true,
            filled: true,
            fillColor: scheme.surfaceContainerLow,
          ),
        ),
        const SizedBox(height: AppSpace.sm),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: <Widget>[
              Padding(
                padding: const EdgeInsetsDirectional.only(end: 6),
                child: ChoiceChip(
                  label: Text('الكل (${controller.landmarks.length})'),
                  selected:
                      controller.selectedCategoryFilterForLandmarks == null,
                  onSelected: (_) =>
                      controller.setLandmarkCategoryFilter(null),
                ),
              ),
              ...LandmarkCategory.values.map((LandmarkCategory cat) {
                final bool selected =
                    controller.selectedCategoryFilterForLandmarks == cat;
                return Padding(
                  padding: const EdgeInsetsDirectional.only(end: 6),
                  child: ChoiceChip(
                    avatar: Icon(
                      LandmarkCategoryUiHelper.iconFor(cat),
                      size: 16,
                      color: selected
                          ? scheme.onSecondary
                          : scheme.onSurfaceVariant,
                    ),
                    label: Text(
                      '${LandmarkCategoryUiHelper.labelAr(cat)} (${cat.toFirestore()})',
                      style: textTheme.labelSmall?.copyWith(
                        color: selected ? scheme.onSecondary : scheme.onSurface,
                      ),
                    ),
                    selectedColor: scheme.secondary,
                    selected: selected,
                    onSelected: (bool val) {
                      controller.setLandmarkCategoryFilter(val ? cat : null);
                    },
                  ),
                );
              }),
            ],
          ),
        ),
        const SizedBox(height: AppSpace.md),
        ...filtered.map((LandmarkModel lm) {
          final bool isActive = lm.status == RecordStatus.ACTIVE;
          return Card(
            margin: const EdgeInsetsDirectional.only(bottom: AppSpace.sm),
            child: ListTile(
              leading: CircleAvatar(
                backgroundColor: scheme.secondaryContainer,
                child: Icon(
                  LandmarkCategoryUiHelper.iconFor(lm.category),
                  color: scheme.onSecondaryContainer,
                ),
              ),
              title: Wrap(
                spacing: AppSpace.sm,
                runSpacing: AppSpace.xs,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: <Widget>[
                  Text(
                    '${lm.nameAr} (${lm.nameEn})',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.titleSmall?.copyWith(
                      color: scheme.onSurface,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  StatusPill(status: lm.status),
                ],
              ),
              subtitle: Text(
                '${lm.landmarkId} • الفئة: ${LandmarkCategoryUiHelper.labelAr(lm.category)} (${lm.category.toFirestore()}) • الإحداثيات: (${lm.location.latitude.toStringAsFixed(5)}, ${lm.location.longitude.toStringAsFixed(5)})',
                style: textTheme.bodySmall
                    ?.copyWith(color: scheme.onSurfaceVariant)
                    .tabular,
              ),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  IconButton(
                    icon: Icon(Icons.edit_location_alt, color: scheme.primary),
                    tooltip: 'تعديل المعلم وموقعه على الخريطة',
                    onPressed: () =>
                        _openLandmarkEditor(context, existing: lm),
                  ),
                  IconButton(
                    icon: Icon(
                      isActive
                          ? Icons.archive_outlined
                          : Icons.restore_rounded,
                      color: isActive ? Colors.orange : Colors.green,
                    ),
                    tooltip: isActive ? 'أرشفة المعلم' : 'استعادة المعلم',
                    onPressed: () async {
                      final RecordStatus nextStatus = isActive
                          ? RecordStatus.ARCHIVED
                          : RecordStatus.ACTIVE;
                      await controller.updateLandmarkStatus(
                        lm.landmarkId,
                        nextStatus,
                      );
                      onNotify(
                        'تم تحديث حالة المعلم ${lm.nameAr} إلى ${nextStatus.toFirestore()}',
                      );
                    },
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
