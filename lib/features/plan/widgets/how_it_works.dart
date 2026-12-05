import 'package:flutter/material.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/theme/transit_colors.dart';

/// Idle explainer card shown inside [PlanScreen]'s sheet before planning a route.
class HowItWorksSection extends StatelessWidget {
  const HowItWorksSection({super.key});

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final TextTheme textTheme = Theme.of(context).textTheme;
    final TransitColors transit = TransitColors.of(context);

    return Container(
      padding: const EdgeInsetsDirectional.all(AppSpace.md),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'كيف تعمل',
            style: textTheme.titleMedium?.copyWith(
              color: scheme.onSurface,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: AppSpace.md),
          _HowItWorksRow(
            icon: Icons.search_rounded,
            color: transit.walk,
            text:
                'ابحث من أين تريد أن تبدأ ومن أين تنتهي رحلتك عبر معالم وشوارع العاصمة صنعاء.',
          ),
          const SizedBox(height: AppSpace.sm),
          _HowItWorksRow(
            icon: Icons.alt_route_rounded,
            color: transit.boardStart,
            text:
                'اعثر على أفضل مسار مباشر أو بالتحويل مع حساب المسافة والوقت والتكلفة.',
          ),
          const SizedBox(height: AppSpace.sm),
          _HowItWorksRow(
            icon: Icons.sentiment_satisfied_alt_rounded,
            color: transit.transfer,
            text: 'استمتع بوجهتك: استرخ وتنقل براحة!',
          ),
        ],
      ),
    );
  }
}

class _HowItWorksRow extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String text;

  const _HowItWorksRow({
    required this.icon,
    required this.color,
    required this.text,
  });

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final TextTheme textTheme = Theme.of(context).textTheme;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(AppRadius.chip),
          ),
          child: Icon(icon, size: 18, color: color),
        ),
        const SizedBox(width: AppSpace.sm),
        Expanded(
          child: Text(
            text,
            style: textTheme.bodyMedium?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
        ),
      ],
    );
  }
}
