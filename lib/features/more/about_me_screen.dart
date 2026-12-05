import 'package:flutter/material.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/social_media_button.dart';

/// Developer profile and project story screen.
class AboutMeScreen extends StatelessWidget {
  const AboutMeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final TextTheme textTheme = Theme.of(context).textTheme;

    return Scaffold(
      backgroundColor: scheme.surface,
      appBar: AppBar(
        title: const Text('اعرف عنا'),
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsetsDirectional.all(AppSpace.xl),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Column(
              children: <Widget>[
                const SizedBox(height: AppSpace.md),
                Container(
                  width: 164,
                  height: 164,
                  padding: const EdgeInsetsDirectional.all(AppSpace.xs),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: scheme.surfaceContainerLow,
                    border: Border.all(color: scheme.secondary, width: 2),
                  ),
                  child: ClipOval(
                    child: Image.asset(
                      'assets/images/hashem.jpg',
                      fit: BoxFit.cover,
                      width: 156,
                      height: 156,
                    ),
                  ),
                ),
                const SizedBox(height: AppSpace.xl),
                Container(
                  padding: const EdgeInsetsDirectional.all(AppSpace.xl),
                  decoration: BoxDecoration(
                    color: scheme.surfaceContainerLow,
                    borderRadius: BorderRadius.circular(AppRadius.card),
                    border: Border.all(color: scheme.outlineVariant),
                  ),
                  child: Column(
                    children: <Widget>[
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Icon(
                            Icons.code_rounded,
                            color: scheme.secondary,
                            size: 22,
                          ),
                          const SizedBox(width: AppSpace.sm),
                          Text(
                            'عن المطوّر',
                            textAlign: TextAlign.center,
                            style: textTheme.titleLarge?.copyWith(
                              color: scheme.onSurface,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpace.lg),
                      Text(
                        'مرحبًا، أنا هاشم عصام الشرعي، مطوّر تطبيق "مواصلاتي".\n\n'
                        'قمت بتصميم وتطوير هذا التطبيق بهدف تسهيل التنقّل داخل الشوارع اليمنية عبر توفير وسيلة ذكية لعرض خطوط الباصات والمساعدة في تخطيط الرحلات اليومية.\n\n'
                        'أؤمن أن التكنولوجيا يمكن أن تصنع فرقًا حقيقيًا في حياتنا اليومية، ولهذا حرصت على أن يكون التطبيق بسيطًا، عمليًا، ومتاحًا للجميع.\n\n'
                        'شكرًا لاستخدامك مواصلاتي',
                        textAlign: TextAlign.center,
                        style: textTheme.bodyMedium?.copyWith(
                          height: 1.7,
                          color: scheme.onSurface,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpace.xl),
                Text(
                  'يمكنك دعمي ومتابعتي عبر مواقع التواصل الاجتماعي',
                  textAlign: TextAlign.center,
                  style: textTheme.bodyMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: AppSpace.lg),
                Wrap(
                  spacing: AppSpace.lg,
                  runSpacing: AppSpace.md,
                  alignment: WrapAlignment.center,
                  children: <Widget>[
                    SocialMediaButton(
                      iconPath: 'assets/icons/whatsapp.png',
                      color: const Color(0xFF25D366),
                      semanticLabel: 'واتساب',
                      onTap: () =>
                          launchExternalUrl('https://wa.me/967772792995'),
                    ),
                    SocialMediaButton(
                      iconPath: 'assets/icons/facebook.png',
                      color: const Color(0xFF1877F2),
                      semanticLabel: 'فيسبوك',
                      onTap: () => launchExternalUrl(
                        'https://www.facebook.com/H.ALsharee',
                      ),
                    ),
                    SocialMediaButton(
                      iconPath: 'assets/icons/instagram.png',
                      color: const Color(0xFFE4405F),
                      semanticLabel: 'إنستغرام',
                      onTap: () => launchExternalUrl(
                        'https://www.instagram.com/mr.has7em',
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpace.xl),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
