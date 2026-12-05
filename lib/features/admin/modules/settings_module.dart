import 'package:flutter/material.dart';
import '../../../core/models/models.dart';
import '../../../core/theme/app_tokens.dart';
import '../state/admin_dashboard_controller.dart';
import '../widgets/module_header.dart';
import 'cities_module.dart' show AdminNotifyCallback;

/// Module 5: System Settings (`settings/general`) & Database Seeder action.
class SettingsModule extends StatelessWidget {
  final AdminDashboardController controller;
  final AdminNotifyCallback onNotify;

  const SettingsModule({
    super.key,
    required this.controller,
    required this.onNotify,
  });

  Future<void> _saveSettings() async {
    await controller.saveSettingsChanges();
    onNotify('تم حفظ إعدادات النظام (settings/general) وتحديث الكاش بنجاح');
  }

  Future<void> _runSeeder() async {
    final ({String message, bool isError}) res =
        await controller.runDatabaseSeeder();
    onNotify(res.message, isError: res.isError);
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final TextTheme textTheme = Theme.of(context).textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        AdminModuleHeader(
          title:
              'إعدادات النظام وأداة الزراعة (Settings Module - وثيقة settings/general)',
          subtitle:
              'ضبط نطاق المشي والتحويل، رسالة الصيانة للركاب، المدن المفعلة، ومزامنة بيانات صنعاء القياسية',
          actionLabel: 'حفظ الإعدادات',
          onAction: _saveSettings,
        ),
        const SizedBox(height: AppSpace.md),
        Card(
          color: scheme.secondaryContainer.withValues(alpha: 0.4),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.card),
            side: BorderSide(color: scheme.secondary),
          ),
          child: Padding(
            padding: const EdgeInsetsDirectional.all(AppSpace.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Icon(Icons.storage_rounded, color: scheme.secondary),
                    const SizedBox(width: AppSpace.sm),
                    Expanded(
                      child: Text(
                        'مزامنة وزراعة بيانات صنعاء القياسية (Database Seeder v1.1)',
                        style: textTheme.titleMedium?.copyWith(
                          color: scheme.onSurface,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpace.xs),
                Text(
                  'يقوم هذا الإجراء بزراعة وتحديث المجموعات السبع في Firestore (transport_versions, settings, cities, admins, 14 landmarks, 5 bus_lines, 10 route_directions) وفق معمارية v1.1 بضغطة زر واحدة.',
                  style: textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: AppSpace.md),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: scheme.secondary,
                      foregroundColor: scheme.onSecondary,
                      minimumSize: const Size(double.infinity, 48),
                    ),
                    onPressed: controller.isSeeding ? null : _runSeeder,
                    icon: controller.isSeeding
                        ? SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: scheme.onSecondary,
                            ),
                          )
                        : const Icon(Icons.cloud_upload_outlined),
                    label: const Text(
                      'مزامنة وزراعة بيانات صنعاء القياسية (Run Database Seeder)',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpace.lg),
        Card(
          child: Padding(
            padding: const EdgeInsetsDirectional.all(AppSpace.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                LayoutBuilder(
                  builder: (BuildContext context, BoxConstraints constraints) {
                    final Widget walkingField = TextField(
                      controller: controller.walkingThresholdCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText:
                            'حد مسافة المشي بالمتر (walkingThreshold — افتراضي 500)',
                        prefixIcon: Icon(Icons.directions_walk),
                      ),
                    );
                    final Widget transferField = TextField(
                      controller: controller.transferThresholdCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText:
                            'حد مسافة التحويل بالمتر (transferThreshold — افتراضي 150)',
                        prefixIcon: Icon(Icons.transfer_within_a_station),
                      ),
                    );
                    if (constraints.maxWidth >= 560) {
                      return Row(
                        children: <Widget>[
                          Expanded(child: walkingField),
                          const SizedBox(width: AppSpace.md),
                          Expanded(child: transferField),
                        ],
                      );
                    }
                    return Column(
                      children: <Widget>[
                        walkingField,
                        const SizedBox(height: AppSpace.md),
                        transferField,
                      ],
                    );
                  },
                ),
                const SizedBox(height: AppSpace.md),
                TextField(
                  controller: controller.maintenanceMsgCtrl,
                  decoration: const InputDecoration(
                    labelText:
                        'رسالة الصيانة والتنبيه للركاب (maintenanceMessage — اتركها فارغة لإخفاء التنبيه)',
                    prefixIcon: Icon(Icons.campaign_outlined),
                  ),
                ),
                const SizedBox(height: AppSpace.md),
                TextField(
                  controller: controller.currentVersionIdCtrl,
                  decoration: const InputDecoration(
                    labelText: 'الإصدار النشط الحالي (currentVersionId)',
                    prefixIcon: Icon(Icons.verified_outlined),
                  ),
                ),
                const SizedBox(height: AppSpace.md),
                Text(
                  'المدن المفعلة في النظام (enabledCities):',
                  style: textTheme.titleSmall?.copyWith(
                    color: scheme.onSurface,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: AppSpace.sm),
                Wrap(
                  spacing: AppSpace.sm,
                  runSpacing: AppSpace.sm,
                  children: controller.cities.map((CityModel c) {
                    final bool isSelected =
                        controller.enabledCitiesSelection.contains(c.cityId);
                    return FilterChip(
                      label: Text('${c.nameAr} (${c.cityId})'),
                      selected: isSelected,
                      onSelected: (bool val) =>
                          controller.toggleEnabledCity(c.cityId, val),
                    );
                  }).toList(),
                ),
                const SizedBox(height: AppSpace.lg),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: scheme.tertiary,
                      foregroundColor: scheme.onTertiary,
                      minimumSize: const Size(double.infinity, 48),
                    ),
                    onPressed: _saveSettings,
                    icon: const Icon(Icons.save_outlined),
                    label: const Text(
                      'حفظ وتطبيق إعدادات النظام فوراً',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
