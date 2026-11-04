import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

/// Shared helper to open external URLs (WhatsApp, Facebook, Instagram, etc.).
Future<void> launchExternalUrl(String url) async {
  final Uri uri = Uri.parse(url);
  if (await canLaunchUrl(uri)) {
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  } else {
    throw Exception('Could not launch $url');
  }
}

/// Shared social media icon button used in About Me and Contact Us screens.
class SocialMediaButton extends StatelessWidget {
  final String iconPath;
  final Color color;
  final VoidCallback onTap;

  const SocialMediaButton({
    super.key,
    required this.iconPath,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: SizedBox(
        width: 100,
        height: 110,
        child: Padding(
          padding: const EdgeInsets.all(12.0),
          child: Image.asset(
            iconPath,
            width: 48,
            height: 68,
          ),
        ),
      ),
    );
  }
}
