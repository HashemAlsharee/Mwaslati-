import 'package:flutter/material.dart';
import '../../../core/models/models.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/ui/status_pill.dart';
import '../admin_login_screen.dart';
import '../state/admin_dashboard_controller.dart';
import '../widgets/admin_stat_card.dart';
import '../widgets/module_header.dart';

/// Module 7: Super Admin Profile, collection health stats, and logout (`admins` collection).
class ProfileModule extends StatelessWidget {
  final AdminDashboardController controller;

  const ProfileModule({
    super.key,
    required this.controller,
  });

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final TextTheme textTheme = Theme.of(context).textTheme;
    final AdminModel? admin = controller.currentAdmin;
    final int activeLines = controller.busLines
        .where((BusLineModel l) => l.status == RecordStatus.ACTIVE)
        .length;
    final int activeDirs = controller.routeDirections
        .where((RouteDirectionModel d) => d.status == RecordStatus.ACTIVE)
        .length;
    final int activeLandmarks = controller.landmarks
        .where((LandmarkModel l) => l.status == RecordStatus.ACTIVE)
        .length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        const AdminModuleHeader(
          title: 'الملف الشخصي للمشرف العام وحالة النظام (Profile Module)',
          subtitle:
              'بيانات حساب المشرف المصرح له من مجموعة admins وملخص المجموعات السبع في النظام',
        ),
        const SizedBox(height: AppSpace.md),
        Card(
          child: Padding(
            padding: const EdgeInsetsDirectional.all(AppSpace.xl),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    CircleAvatar(
                      radius: 32,
                      backgroundColor: scheme.secondaryContainer,
                      child: Icon(
                        Icons.verified_user_rounded,
                        size: 34,
                        color: scheme.onSecondaryContainer,
                      ),
                    ),
                    const SizedBox(width: AppSpace.lg),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            admin?.email ?? 'admin@mwasalati.ye',
                            style: textTheme.titleMedium?.copyWith(
                              color: scheme.onSurface,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: AppSpace.xs),
                          Text(
                            'المعرف (uid): ${admin?.uid ?? controller.adminUid}',
                            style: textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: AppSpace.sm),
                          Wrap(
                            spacing: AppSpace.sm,
                            runSpacing: AppSpace.xs,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: <Widget>[
                              Container(
                                padding: const EdgeInsetsDirectional.symmetric(
                                  horizontal: AppSpace.sm,
                                  vertical: AppSpace.xs,
                                ),
                                decoration: BoxDecoration(
                                  color: scheme.primaryContainer,
                                  borderRadius:
                                      BorderRadius.circular(AppRadius.chip),
                                ),
                                child: Text(
                                  'الصلاحية: ${admin?.role.toFirestore() ?? 'SUPER_ADMIN'}',
                                  style: textTheme.labelSmall?.copyWith(
                                    color: scheme.onPrimaryContainer,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              StatusPill(
                                status: admin?.status ?? RecordStatus.ACTIVE,
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const Divider(height: 30),
                Text(
                  'ملخص حالة المجموعات السبع (Mwasalati Architecture v1.1):',
                  style: textTheme.titleSmall?.copyWith(
                    color: scheme.onSurface,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: AppSpace.md),
                Wrap(
                  spacing: AppSpace.md,
                  runSpacing: AppSpace.md,
                  children: <Widget>[
                    AdminStatCard(
                      label: 'المدن (cities)',
                      value: '${controller.cities.length}',
                      color: Colors.teal,
                    ),
                    AdminStatCard(
                      label: 'الخطوط النشطة (bus_lines)',
                      value: '$activeLines / ${controller.busLines.length}',
                      color: scheme.primary,
                    ),
                    AdminStatCard(
                      label: 'مسارات الاتجاهات (route_directions)',
                      value:
                          '$activeDirs / ${controller.routeDirections.length}',
                      color: scheme.tertiary,
                    ),
                    AdminStatCard(
                      label: 'المعالم المستقلة (landmarks)',
                      value:
                          '$activeLandmarks / ${controller.landmarks.length}',
                      color: scheme.secondary,
                    ),
                    AdminStatCard(
                      label: 'الإصدار المنشور (transport_versions)',
                      value: controller.currentVersionId,
                      color: Colors.purple,
                    ),
                  ],
                ),
                const SizedBox(height: AppSpace.xl),
                LayoutBuilder(
                  builder: (BuildContext context, BoxConstraints constraints) {
                    final Widget backButton = OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 48),
                      ),
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.arrow_back_rounded),
                      label: const Text(
                        'العودة لواجهة الراكب',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    );
                    final Widget logoutButton = FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: scheme.error,
                        foregroundColor: scheme.onError,
                        minimumSize: const Size(0, 48),
                      ),
                      onPressed: () async {
                        await controller.logout();
                        if (!context.mounted) return;
                        Navigator.of(context).pushReplacement(
                          MaterialPageRoute<void>(
                            builder: (_) => const AdminLoginScreen(),
                          ),
                        );
                      },
                      icon: const Icon(Icons.logout_rounded),
                      label: const Text(
                        'تسجيل الخروج من لوحة المشرف',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    );

                    if (constraints.maxWidth >= 520) {
                      return Row(
                        children: <Widget>[
                          Expanded(child: backButton),
                          const SizedBox(width: AppSpace.md),
                          Expanded(child: logoutButton),
                        ],
                      );
                    }
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        backButton,
                        const SizedBox(height: AppSpace.sm),
                        logoutButton,
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
