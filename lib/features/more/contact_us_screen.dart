import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/social_media_button.dart';

/// Feedback and social contact screen.
class ContactUsScreen extends StatelessWidget {
  const ContactUsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final TextTheme textTheme = Theme.of(context).textTheme;

    return Scaffold(
      backgroundColor: scheme.surface,
      appBar: AppBar(
        title: const Text('تواصل معنا'),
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
                  padding: const EdgeInsetsDirectional.all(AppSpace.md),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: scheme.surfaceContainerLow,
                    border: Border.all(color: scheme.outlineVariant),
                  ),
                  child: ClipOval(
                    child: SvgPicture.asset(
                      'assets/images/contact.svg',
                      fit: BoxFit.contain,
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
                  child: Text(
                    'نحن دائمًا سعداء بسماع آرائك وملاحظاتك!\nسواء كنت تواجه مشكلة في التطبيق، لديك اقتراح لتحسين الخدمة، أو ترغب في التواصل معنا لسبب آخر، لا تتردد!',
                    textAlign: TextAlign.center,
                    style: textTheme.bodyLarge?.copyWith(
                      height: 1.7,
                      color: scheme.onSurface,
                    ),
                  ),
                ),
                const SizedBox(height: AppSpace.xl),
                Text(
                  'تابع مواصلاتي على وسائل التواصل الاجتماعي لمعرفة كل ما هو جديد',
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
