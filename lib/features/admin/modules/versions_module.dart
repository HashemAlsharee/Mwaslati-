import 'package:flutter/material.dart';
import '../../../core/models/models.dart';
import '../../../core/theme/app_tokens.dart';
import '../state/admin_dashboard_controller.dart';
import '../widgets/module_header.dart';
import 'cities_module.dart' show AdminNotifyCallback;

/// Module 6: Transport Versions creation and single-published enforcement (`transport_versions`).
class VersionsModule extends StatelessWidget {
  final AdminDashboardController controller;
  final AdminNotifyCallback onNotify;

  const VersionsModule({
    super.key,
    required this.controller,
    required this.onNotify,
  });

  Future<void> _showCreateVersionDialog(BuildContext context) async {
    final int nextVer = controller.versions.length + 1;
    final TextEditingController verIdCtrl =
        TextEditingController(text: 'v$nextVer');
    final TextEditingController descCtrl = TextEditingController();
    bool publishImmediately = false;

    final bool? created = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) {
        return StatefulBuilder(
          builder: (BuildContext ctx, StateSetter setDialogState) {
            return AlertDialog(
              title: const Text(
                'إنشاء إصدار بيانات جديد (transport_versions)',
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  TextField(
                    controller: verIdCtrl,
                    decoration: const InputDecoration(
                      labelText: 'معرف الإصدار (versionId مثل v2)',
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: AppSpace.sm),
                  TextField(
                    controller: descCtrl,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      labelText: 'وصف الإصدار (description)',
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: AppSpace.sm),
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text(
                      'نشر هذا الإصدار فوراً (يجعل published = true ويلغي نشر السابقة)',
                      style: TextStyle(fontSize: 13),
                    ),
                    value: publishImmediately,
                    onChanged: (bool? val) {
                      setDialogState(
                        () => publishImmediately = val ?? false,
                      );
                    },
                  ),
                ],
              ),
              actions: <Widget>[
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(false),
                  child: const Text('إلغاء'),
                ),
                FilledButton(
                  onPressed: () async {
                    final String id = verIdCtrl.text.trim();
                    if (id.isEmpty) return;
                    final DateTime now = DateTime.now();
                    final TransportVersionModel newVer = TransportVersionModel(
                      versionId: id,
                      description: descCtrl.text.trim().isEmpty
                          ? 'تحديث بيانات شبكة خطوط النقل ($id)'
                          : descCtrl.text.trim(),
                      published: publishImmediately,
                      publishedAt: publishImmediately ? now : null,
                      createdAt: now,
                      createdBy: controller.adminUid,
                    );
                    await controller.createVersion(newVer);
                    if (ctx.mounted) {
                      Navigator.of(ctx).pop(true);
                    }
                  },
                  child: const Text('إنشاء الإصدار'),
                ),
              ],
            );
          },
        );
      },
    );

    verIdCtrl.dispose();
    descCtrl.dispose();

    if (created == true) {
      onNotify('تم إنشاء الإصدار الجديد بنجاح');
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
          title:
              'إدارة إصدارات النقل (Versions Module - مجموعة transport_versions)',
          subtitle:
              'تطبيق القيد الصارم في v1.1: إصدار واحد فقط يكون منشوراً (published == true) ومرتبطاً بـ settings/general.currentVersionId',
          actionLabel: 'إنشاء إصدار جديد',
          onAction: () => _showCreateVersionDialog(context),
        ),
        const SizedBox(height: AppSpace.md),
        ...controller.versions.map((TransportVersionModel ver) {
          final bool isPublished = ver.published;
          return Card(
            margin: const EdgeInsetsDirectional.only(bottom: AppSpace.sm),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppRadius.card),
              side: BorderSide(
                color: isPublished ? scheme.tertiary : scheme.outlineVariant,
                width: isPublished ? 2 : 1,
              ),
            ),
            child: Padding(
              padding: const EdgeInsetsDirectional.all(AppSpace.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      CircleAvatar(
                        backgroundColor: isPublished
                            ? scheme.tertiaryContainer
                            : scheme.surfaceContainerHigh,
                        child: Icon(
                          isPublished
                              ? Icons.check_circle_outline
                              : Icons.history,
                          color: isPublished
                              ? scheme.onTertiaryContainer
                              : scheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(width: AppSpace.md),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Wrap(
                              spacing: AppSpace.sm,
                              runSpacing: AppSpace.xs,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: <Widget>[
                                Text(
                                  'الإصدار: ${ver.versionId}',
                                  style: textTheme.titleSmall?.copyWith(
                                    color: scheme.onSurface,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsetsDirectional.symmetric(
                                    horizontal: AppSpace.sm,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: isPublished
                                        ? scheme.tertiaryContainer
                                        : scheme.surfaceContainerHigh,
                                    borderRadius: BorderRadius.circular(
                                      AppRadius.chip,
                                    ),
                                  ),
                                  child: Text(
                                    isPublished
                                        ? 'منشور حالياً (PUBLISHED)'
                                        : 'غير منشور',
                                    style: textTheme.labelSmall?.copyWith(
                                      color: isPublished
                                          ? scheme.onTertiaryContainer
                                          : scheme.onSurfaceVariant,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: AppSpace.xs),
                            Text(
                              '${ver.description}\nبواسطة: ${ver.createdBy} • تاريخ الإنشاء: ${ver.createdAt.toIso8601String().split('T').first}',
                              style: textTheme.bodySmall?.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpace.sm),
                  Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: isPublished
                        ? Chip(
                            label: Text(
                              'الإصدار المعتمد',
                              style: textTheme.labelSmall?.copyWith(
                                color: scheme.onTertiaryContainer,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            backgroundColor: scheme.tertiaryContainer,
                          )
                        : FilledButton.icon(
                            onPressed: () async {
                              await controller.publishVersion(ver.versionId);
                              onNotify(
                                'تم نشر الإصدار ${ver.versionId} وتحويل بقية الإصدارات إلى published = false',
                              );
                            },
                            icon: const Icon(Icons.publish, size: 16),
                            label: const Text(
                              'نشر الإصدار (Publish)',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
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
