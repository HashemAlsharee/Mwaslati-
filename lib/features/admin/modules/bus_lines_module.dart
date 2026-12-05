import 'package:flutter/material.dart';
import '../../../core/models/models.dart';
import '../../../core/services/maps_service.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/ui/line_badge.dart';
import '../../../core/widgets/ui/status_pill.dart';
import '../state/admin_dashboard_controller.dart';
import '../widgets/module_header.dart';
import 'cities_module.dart' show AdminNotifyCallback;

/// Module 2: Bus Lines CRUD & Soft-Archive management (`bus_lines` collection).
class BusLinesModule extends StatelessWidget {
  final AdminDashboardController controller;
  final AdminNotifyCallback onNotify;

  const BusLinesModule({
    super.key,
    required this.controller,
    required this.onNotify,
  });

  Future<void> _showBusLineDialog(
    BuildContext context, {
    BusLineModel? existing,
  }) async {
    final int nextNum = controller.busLines.length + 1;
    final TextEditingController lineIdCtrl = TextEditingController(
      text: existing?.lineId ?? 'line_sna$nextNum',
    );
    final TextEditingController lineCodeCtrl = TextEditingController(
      text: existing?.lineCode ?? 'SNA$nextNum',
    );
    final TextEditingController nameArCtrl =
        TextEditingController(text: existing?.nameAr ?? '');
    final TextEditingController nameEnCtrl =
        TextEditingController(text: existing?.nameEn ?? '');
    final TextEditingController colorCtrl = TextEditingController(
      text: existing?.routeColor ?? kPresetRouteColors.first,
    );
    final TextEditingController versionCtrl = TextEditingController(
      text: existing?.versionId ?? controller.currentVersionId,
    );
    String selectedCapacity = existing?.passengerCapacity ?? '14';
    String selectedCityId = existing?.cityId ??
        (controller.cities.isNotEmpty
            ? controller.cities.first.cityId
            : 'sanaa');
    RecordStatus status = existing?.status ?? RecordStatus.ACTIVE;

    final BusLineModel? result = await showDialog<BusLineModel>(
      context: context,
      builder: (BuildContext ctx) {
        return StatefulBuilder(
          builder: (BuildContext ctx, StateSetter setDialogState) {
            final Color previewColor =
                MapsService.parseHexColor(colorCtrl.text);
            return AlertDialog(
              title: Text(
                existing == null
                    ? 'إضافة خط باص جديد (bus_lines)'
                    : 'تعديل خط الباص (${existing.lineCode})',
              ),
              content: SingleChildScrollView(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 480),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: TextField(
                              controller: lineIdCtrl,
                              readOnly: existing != null,
                              decoration: const InputDecoration(
                                labelText: 'معرف الخط (lineId)',
                                isDense: true,
                              ),
                            ),
                          ),
                          const SizedBox(width: AppSpace.sm),
                          Expanded(
                            child: TextField(
                              controller: lineCodeCtrl,
                              decoration: const InputDecoration(
                                labelText: 'رمز الخط (lineCode مثل SNA1)',
                                isDense: true,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpace.sm),
                      TextField(
                        controller: nameArCtrl,
                        decoration: const InputDecoration(
                          labelText: 'اسم الخط بالعربية (nameAr)',
                          isDense: true,
                        ),
                      ),
                      const SizedBox(height: AppSpace.sm),
                      TextField(
                        controller: nameEnCtrl,
                        decoration: const InputDecoration(
                          labelText: 'اسم الخط بالإنجليزية (nameEn)',
                          isDense: true,
                        ),
                      ),
                      const SizedBox(height: AppSpace.sm),
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              value: <String>{
                                '7',
                                '14',
                                '24',
                                '7/14',
                                selectedCapacity,
                              }.contains(selectedCapacity)
                                  ? selectedCapacity
                                  : '14',
                              decoration: const InputDecoration(
                                labelText: 'سعة الباص (passengerCapacity)',
                                isDense: true,
                              ),
                              items: <String>{
                                '7',
                                '14',
                                '24',
                                '7/14',
                                selectedCapacity,
                              }.map((String cap) {
                                return DropdownMenuItem<String>(
                                  value: cap,
                                  child: Text(
                                    PassengerCapacityFormatter.format(cap),
                                  ),
                                );
                              }).toList(),
                              onChanged: (String? val) {
                                if (val != null) {
                                  setDialogState(() => selectedCapacity = val);
                                }
                              },
                            ),
                          ),
                          const SizedBox(width: AppSpace.sm),
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              value: selectedCityId,
                              decoration: const InputDecoration(
                                labelText: 'المدينة (cityId)',
                                isDense: true,
                              ),
                              items: controller.cities.map((CityModel c) {
                                return DropdownMenuItem<String>(
                                  value: c.cityId,
                                  child: Text('${c.nameAr} (${c.cityId})'),
                                );
                              }).toList(),
                              onChanged: (String? val) {
                                if (val != null) {
                                  setDialogState(() => selectedCityId = val);
                                }
                              },
                            ),
                          ),
                          const SizedBox(width: AppSpace.sm),
                          Expanded(
                            child: DropdownButtonFormField<RecordStatus>(
                              value: status,
                              decoration: const InputDecoration(
                                labelText: 'الحالة (status)',
                                isDense: true,
                              ),
                              items: const <DropdownMenuItem<RecordStatus>>[
                                DropdownMenuItem<RecordStatus>(
                                  value: RecordStatus.ACTIVE,
                                  child: Text('نشط (ACTIVE)'),
                                ),
                                DropdownMenuItem<RecordStatus>(
                                  value: RecordStatus.ARCHIVED,
                                  child: Text('مؤرشف (ARCHIVED)'),
                                ),
                              ],
                              onChanged: (RecordStatus? val) {
                                if (val != null) {
                                  setDialogState(() => status = val);
                                }
                              },
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpace.md),
                      Text(
                        'لون الخط على الخريطة (routeColor Hex):',
                        style: Theme.of(ctx).textTheme.labelLarge,
                      ),
                      const SizedBox(height: AppSpace.sm),
                      Wrap(
                        spacing: AppSpace.sm,
                        runSpacing: AppSpace.sm,
                        children: kPresetRouteColors.map((String hex) {
                          final Color c = MapsService.parseHexColor(hex);
                          final bool selected =
                              colorCtrl.text.toUpperCase() == hex.toUpperCase();
                          return InkWell(
                            onTap: () {
                              setDialogState(() {
                                colorCtrl.text = hex;
                              });
                            },
                            child: CircleAvatar(
                              radius: 16,
                              backgroundColor: c,
                              child: selected
                                  ? const Icon(
                                      Icons.check,
                                      color: Colors.white,
                                      size: 18,
                                    )
                                  : null,
                            ),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: AppSpace.sm),
                      Row(
                        children: <Widget>[
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: previewColor,
                              borderRadius:
                                  BorderRadius.circular(AppRadius.chip),
                            ),
                          ),
                          const SizedBox(width: AppSpace.sm),
                          Expanded(
                            child: TextField(
                              controller: colorCtrl,
                              onChanged: (_) => setDialogState(() {}),
                              decoration: const InputDecoration(
                                labelText: 'كود اللون (Hex مثل #1E88E5)',
                                isDense: true,
                              ),
                            ),
                          ),
                          const SizedBox(width: AppSpace.sm),
                          Expanded(
                            child: TextField(
                              controller: versionCtrl,
                              decoration: const InputDecoration(
                                labelText: 'الإصدار (versionId)',
                                isDense: true,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              actions: <Widget>[
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  child: const Text('إلغاء'),
                ),
                FilledButton(
                  onPressed: () {
                    final String id = lineIdCtrl.text.trim();
                    final String code = lineCodeCtrl.text.trim();
                    final String ar = nameArCtrl.text.trim();
                    if (id.isEmpty || code.isEmpty || ar.isEmpty) return;
                    final DateTime now = DateTime.now();
                    Navigator.of(ctx).pop(
                      BusLineModel(
                        lineId: id,
                        lineCode: code,
                        cityId: selectedCityId,
                        nameAr: ar,
                        nameEn: nameEnCtrl.text.trim().isEmpty
                            ? ar
                            : nameEnCtrl.text.trim(),
                        routeColor: colorCtrl.text.trim().isEmpty
                            ? '#1976D2'
                            : colorCtrl.text.trim(),
                        passengerCapacity: selectedCapacity,
                        status: status,
                        versionId: versionCtrl.text.trim().isEmpty
                            ? controller.currentVersionId
                            : versionCtrl.text.trim(),
                        createdAt: existing?.createdAt ?? now,
                        updatedAt: now,
                        publishedAt: existing?.publishedAt ?? now,
                        createdBy: existing?.createdBy ?? controller.adminUid,
                        updatedBy: controller.adminUid,
                      ),
                    );
                  },
                  child: const Text('حفظ خط الباص'),
                ),
              ],
            );
          },
        );
      },
    );

    lineIdCtrl.dispose();
    lineCodeCtrl.dispose();
    nameArCtrl.dispose();
    nameEnCtrl.dispose();
    colorCtrl.dispose();
    versionCtrl.dispose();

    if (result != null) {
      await controller.saveBusLine(result);
      onNotify('تم حفظ خط الباص (${result.lineCode}) بنجاح');
    }
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final TextTheme textTheme = Theme.of(context).textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        AdminModuleHeader(
          title: 'إدارة خطوط الباصات (BusLines Module - مجموعة bus_lines)',
          subtitle:
              'إضافة، تعديل، أرشفة (ARCHIVED) واستعادة (ACTIVE) خطوط النقل العام مع ألوانها القياسية',
          actionLabel: 'إضافة خط باص جديد',
          onAction: () => _showBusLineDialog(context),
        ),
        const SizedBox(height: AppSpace.md),
        ...controller.busLines.map((BusLineModel line) {
          final Color color = MapsService.parseHexColor(line.routeColor);
          final bool isActive = line.status == RecordStatus.ACTIVE;
          final int dirCount = controller.routeDirections
              .where((RouteDirectionModel d) => d.lineId == line.lineId)
              .length;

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
                    children: <Widget>[
                      Expanded(
                        child: Wrap(
                          spacing: AppSpace.sm,
                          runSpacing: AppSpace.xs,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: <Widget>[
                            LineBadge(
                              lineCode: line.lineCode,
                              color: color,
                              compact: true,
                            ),
                            StatusPill(status: line.status),
                          ],
                        ),
                      ),
                      IconButton(
                        icon: Icon(Icons.alt_route, color: scheme.secondary),
                        tooltip: 'استعراض مسارات الذهاب والعودة لهذا الخط',
                        onPressed: () =>
                            controller.openDirectionsForLine(line.lineId),
                      ),
                      IconButton(
                        icon: Icon(Icons.edit_outlined, color: scheme.primary),
                        tooltip: 'تعديل خط الباص',
                        onPressed: () =>
                            _showBusLineDialog(context, existing: line),
                      ),
                      IconButton(
                        icon: Icon(
                          isActive
                              ? Icons.archive_outlined
                              : Icons.restore_rounded,
                          color: isActive ? Colors.orange : Colors.green,
                        ),
                        tooltip:
                            isActive ? 'أرشفة الخط' : 'استعادة وتفعيل الخط',
                        onPressed: () async {
                          final RecordStatus nextStatus = isActive
                              ? RecordStatus.ARCHIVED
                              : RecordStatus.ACTIVE;
                          await controller.updateBusLineStatus(
                            line.lineId,
                            nextStatus,
                          );
                          onNotify(
                            'تم تحديث حالة خط ${line.lineCode} إلى ${nextStatus.toFirestore()}',
                          );
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpace.xs),
                  Text(
                    line.nameAr,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.titleSmall?.copyWith(
                      color: scheme.onSurface,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: AppSpace.xs),
                  Text(
                    '${line.nameEn} • سعة الباص: ${PassengerCapacityFormatter.format(line.passengerCapacity)} • المدينة: ${line.cityId} • اللون: ${line.routeColor} • الاتجاهات المسجلة: $dirCount • الإصدار: ${line.versionId}',
                    style: textTheme.bodySmall
                        ?.copyWith(color: scheme.onSurfaceVariant)
                        .tabular,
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
