import 'package:flutter/material.dart';
import '../../../core/models/models.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/ui/status_pill.dart';
import '../state/admin_dashboard_controller.dart';
import '../widgets/module_header.dart';

typedef AdminNotifyCallback = void Function(String message, {bool isError});

/// Module 1: Cities CRUD & Soft-Archive management (`cities` collection).
class CitiesModule extends StatelessWidget {
  final AdminDashboardController controller;
  final AdminNotifyCallback onNotify;

  const CitiesModule({
    super.key,
    required this.controller,
    required this.onNotify,
  });

  Future<void> _showCityDialog(
    BuildContext context, {
    CityModel? existing,
  }) async {
    final TextEditingController cityIdCtrl =
        TextEditingController(text: existing?.cityId ?? '');
    final TextEditingController nameArCtrl =
        TextEditingController(text: existing?.nameAr ?? '');
    final TextEditingController nameEnCtrl =
        TextEditingController(text: existing?.nameEn ?? '');
    final TextEditingController countryCtrl =
        TextEditingController(text: existing?.country ?? 'YE');
    final TextEditingController versionCtrl = TextEditingController(
      text: existing?.versionId ?? controller.currentVersionId,
    );
    RecordStatus status = existing?.status ?? RecordStatus.ACTIVE;

    final CityModel? result = await showDialog<CityModel>(
      context: context,
      builder: (BuildContext ctx) {
        return StatefulBuilder(
          builder: (BuildContext ctx, StateSetter setDialogState) {
            return AlertDialog(
              title: Text(
                existing == null
                    ? 'إضافة مدينة جديدة (cities)'
                    : 'تعديل مدينة (${existing.nameAr})',
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    TextField(
                      controller: cityIdCtrl,
                      readOnly: existing != null,
                      decoration: const InputDecoration(
                        labelText: 'معرف المدينة (cityId مثل sanaa, aden)',
                        isDense: true,
                      ),
                    ),
                    const SizedBox(height: AppSpace.sm),
                    TextField(
                      controller: nameArCtrl,
                      decoration: const InputDecoration(
                        labelText: 'الاسم بالعربية (nameAr)',
                        isDense: true,
                      ),
                    ),
                    const SizedBox(height: AppSpace.sm),
                    TextField(
                      controller: nameEnCtrl,
                      decoration: const InputDecoration(
                        labelText: 'الاسم بالإنجليزية (nameEn)',
                        isDense: true,
                      ),
                    ),
                    const SizedBox(height: AppSpace.sm),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: TextField(
                            controller: countryCtrl,
                            decoration: const InputDecoration(
                              labelText: 'الدولة (country)',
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
                    const SizedBox(height: AppSpace.sm),
                    DropdownButtonFormField<RecordStatus>(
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
                  ],
                ),
              ),
              actions: <Widget>[
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  child: const Text('إلغاء'),
                ),
                FilledButton(
                  onPressed: () {
                    final String id = cityIdCtrl.text.trim().toLowerCase();
                    final String ar = nameArCtrl.text.trim();
                    if (id.isEmpty || ar.isEmpty) return;
                    final DateTime now = DateTime.now();
                    Navigator.of(ctx).pop(
                      CityModel(
                        cityId: id,
                        nameAr: ar,
                        nameEn: nameEnCtrl.text.trim().isEmpty
                            ? id
                            : nameEnCtrl.text.trim(),
                        country: countryCtrl.text.trim().isEmpty
                            ? 'YE'
                            : countryCtrl.text.trim(),
                        status: status,
                        versionId: versionCtrl.text.trim().isEmpty
                            ? controller.currentVersionId
                            : versionCtrl.text.trim(),
                        createdAt: existing?.createdAt ?? now,
                        updatedAt: now,
                        createdBy: existing?.createdBy ?? controller.adminUid,
                        updatedBy: controller.adminUid,
                      ),
                    );
                  },
                  child: const Text('حفظ'),
                ),
              ],
            );
          },
        );
      },
    );

    cityIdCtrl.dispose();
    nameArCtrl.dispose();
    nameEnCtrl.dispose();
    countryCtrl.dispose();
    versionCtrl.dispose();

    if (result != null) {
      await controller.saveCity(result);
      onNotify('تم حفظ المدينة (${result.nameAr}) بنجاح');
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
          title: 'إدارة المدن (Cities Module - مجموعة cities)',
          subtitle:
              'إضافة وتعديل المدن والتحكم في حالتها (ACTIVE / ARCHIVED) لدعم التوسع المستقبلي',
          actionLabel: 'إضافة مدينة جديدة',
          onAction: () => _showCityDialog(context),
        ),
        const SizedBox(height: AppSpace.md),
        ...controller.cities.map((CityModel city) {
          final bool isActive = city.status == RecordStatus.ACTIVE;
          return Card(
            margin: const EdgeInsetsDirectional.only(bottom: AppSpace.sm),
            child: ListTile(
              leading: CircleAvatar(
                backgroundColor: isActive
                    ? scheme.tertiaryContainer
                    : scheme.surfaceContainerHigh,
                child: Icon(
                  Icons.location_city,
                  color: isActive
                      ? scheme.onTertiaryContainer
                      : scheme.onSurfaceVariant,
                ),
              ),
              title: Wrap(
                spacing: AppSpace.sm,
                runSpacing: AppSpace.xs,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: <Widget>[
                  Text(
                    '${city.nameAr} (${city.nameEn})',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.titleSmall?.copyWith(
                      color: scheme.onSurface,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  StatusPill(status: city.status),
                ],
              ),
              subtitle: Text(
                'cityId: ${city.cityId} • الدولة: ${city.country} • الإصدار: ${city.versionId}',
                style: textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  IconButton(
                    icon: Icon(Icons.edit_outlined, color: scheme.primary),
                    tooltip: 'تعديل المدينة',
                    onPressed: () => _showCityDialog(context, existing: city),
                  ),
                  IconButton(
                    icon: Icon(
                      isActive
                          ? Icons.archive_outlined
                          : Icons.restore_rounded,
                      color: isActive ? Colors.orange : Colors.green,
                    ),
                    tooltip: isActive ? 'أرشفة (ARCHIVED)' : 'تفعيل (ACTIVE)',
                    onPressed: () async {
                      final RecordStatus nextStatus = isActive
                          ? RecordStatus.ARCHIVED
                          : RecordStatus.ACTIVE;
                      await controller.updateCityStatus(
                        city.cityId,
                        nextStatus,
                      );
                      onNotify(
                        'تم تحديث حالة مدينة ${city.nameAr} إلى ${nextStatus.toFirestore()}',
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
