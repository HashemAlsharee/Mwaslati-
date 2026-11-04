import 'package:flutter/material.dart';
import '../../core/widgets/social_media_button.dart';

class AboutMeScreen extends StatelessWidget {
  const AboutMeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: Colors.grey[100],
        appBar: AppBar(
          title: const Text(
            'اعرف عنا',
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 20,
            ),
          ),
          backgroundColor: Colors.white,
          foregroundColor: Colors.black,
          elevation: 1,
          centerTitle: true,
        ),
        body: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              children: [
                const SizedBox(height: 20),

                // Developer Image
                Center(
                  child: Container(
                    width: 180,
                    height: 180,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: Colors.grey.withValues(alpha: 0.3),
                          blurRadius: 10,
                          offset: const Offset(0, 5),
                        ),
                      ],
                    ),
                    child: ClipOval(
                      child: Image.asset(
                        'assets/images/hashem.jpg',
                        fit: BoxFit.cover,
                        width: 180,
                        height: 180,
                      ),
                    ),
                  ),
                ),

                const SizedBox(height: 30),

                // Main content
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.grey.withValues(alpha: 0.1),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: const Column(
                    children: [
                      // Title
                      Text(
                        ' عن المطوّر 👨‍💻',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: Colors.black87,
                        ),
                        textAlign: TextAlign.center,
                      ),

                      SizedBox(height: 20),

                      // Main paragraph
                      Text(
                        'مرحبًا، أنا هاشم عصام الشرعي، مطوّر تطبيق "مواصلاتي".\n\n'
                        'قمت بتصميم وتطوير هذا التطبيق بهدف تسهيل التنقّل داخل الشوارع اليمنية عبر توفير وسيلة ذكية لعرض خطوط الباصات والمساعدة في تخطيط الرحلات اليومية.\n\n'
                        'أؤمن أن التكنولوجيا يمكن أن تصنع فرقًا حقيقيًا في حياتنا اليومية، ولهذا حرصت على أن يكون التطبيق بسيطًا، عمليًا، ومتاحًا للجميع.\n\n'
                        'شكرًا لاستخدامك مواصلاتي 🤝',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 14,
                          height: 1.6,
                          color: Colors.black87,
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 30),

                // Subtitle
                const Text(
                  'يمكنك دعمي ومتابعتي عبر مواقع التواصل الاجتماعي',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 14,
                    color: Colors.grey,
                    fontWeight: FontWeight.w500,
                  ),
                ),

                const SizedBox(height: 30),

                // Social Media Icons
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    SocialMediaButton(
                      iconPath: 'assets/icons/whatsapp.png',
                      color: const Color(0xFF25D366),
                      onTap: () => launchExternalUrl('https://wa.me/967772792995'),
                    ),
                    SocialMediaButton(
                      iconPath: 'assets/icons/facebook.png',
                      color: const Color(0xFF1877F2),
                      onTap: () => launchExternalUrl('https://www.facebook.com/H.ALsharee'),
                    ),
                    SocialMediaButton(
                      iconPath: 'assets/icons/instagram.png',
                      color: const Color(0xFFE4405F),
                      onTap: () => launchExternalUrl('https://www.instagram.com/mr.has7em'),
                    ),
                  ],
                ),

                const SizedBox(height: 40),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
