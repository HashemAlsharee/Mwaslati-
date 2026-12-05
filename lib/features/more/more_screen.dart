import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:provider/provider.dart';
import '../../core/providers/theme_provider.dart';
import '../../core/theme/app_tokens.dart';
import '../admin/admin_login_screen.dart';
import 'about_me_screen.dart';
import 'contact_us_screen.dart';

/// More & Preferences tab with grouped Material 3 sections and inline
/// 3-way theme mode selector (`فاتح / داكن / تلقائي`).
class MoreScreen extends StatelessWidget {
  const MoreScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final TextTheme textTheme = Theme.of(context).textTheme;

    return Scaffold(
      backgroundColor: scheme.surface,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsetsDirectional.symmetric(
            horizontal: AppSpace.lg,
            vertical: AppSpace.lg,
          ),
          children: <Widget>[
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    // Compact branded header card
                    Container(
                      padding: const EdgeInsetsDirectional.all(AppSpace.lg),
                      decoration: BoxDecoration(
                        color: scheme.surfaceContainerLow,
                        borderRadius: BorderRadius.circular(AppRadius.card),
                        border: Border.all(color: scheme.outlineVariant),
                      ),
                      child: Column(
                        children: <Widget>[
                          SizedBox(
                            height: 140,
                            child: SvgPicture.asset(
                              'assets/images/more.svg',
                              fit: BoxFit.contain,
                            ),
                          ),
                          const SizedBox(height: AppSpace.md),
                          Text(
                            'مواصلاتي',
                            textAlign: TextAlign.center,
                            style: textTheme.headlineSmall?.copyWith(
                              color: scheme.onSurface,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: AppSpace.xs),
                          Text(
                            'دليلك الذكي لخطوط النقل العام وتخطيط الرحلات',
                            textAlign: TextAlign.center,
                            style: textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpace.xl),

                    // Theme mode section
                    const _SectionHeader(title: 'المظهر'),
                    const SizedBox(height: AppSpace.sm),
                    Container(
                      padding: const EdgeInsetsDirectional.all(AppSpace.md),
                      decoration: BoxDecoration(
                        color: scheme.surfaceContainerLow,
                        borderRadius: BorderRadius.circular(AppRadius.card),
                        border: Border.all(color: scheme.outlineVariant),
                      ),
                      child: Selector<ThemeProvider, ThemeMode>(
                        selector: (_, ThemeProvider tp) => tp.themeMode,
                        builder: (
                          BuildContext context,
                          ThemeMode mode,
                          Widget? _,
                        ) {
                          return _ThemeModeSegmentedControl(
                            selectedMode: mode,
                            onChanged: (ThemeMode next) {
                              context.read<ThemeProvider>().setTheme(next);
                            },
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: AppSpace.xl),

                    // Application links group
                    const _SectionHeader(title: 'التطبيق'),
                    const SizedBox(height: AppSpace.sm),
                    Container(
                      decoration: BoxDecoration(
                        color: scheme.surfaceContainerLow,
                        borderRadius: BorderRadius.circular(AppRadius.card),
                        border: Border.all(color: scheme.outlineVariant),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Column(
                        children: <Widget>[
                          _MoreMenuTile(
                            icon: Icons.phone_outlined,
                            label: 'تواصل معنا',
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => const ContactUsScreen(),
                              ),
                            ),
                          ),
                          const Divider(height: 1),
                          _MoreMenuTile(
                            icon: Icons.info_outline_rounded,
                            label: 'اعرف عنا',
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => const AboutMeScreen(),
                              ),
                            ),
                          ),
                          const Divider(height: 1),
                          _MoreMenuTile(
                            icon: Icons.settings_outlined,
                            label: 'الإعدادات',
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => const SettingsScreen(),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpace.xl),

                    // Administration section
                    const _SectionHeader(title: 'الإدارة'),
                    const SizedBox(height: AppSpace.sm),
                    Container(
                      decoration: BoxDecoration(
                        color: scheme.surfaceContainerLow,
                        borderRadius: BorderRadius.circular(AppRadius.card),
                        border: Border.all(color: scheme.outlineVariant),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: _MoreMenuTile(
                        icon: Icons.admin_panel_settings_outlined,
                        label: 'لوحة تحكم المشرف (Admin Dashboard)',
                        useSecondaryAccent: true,
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const AdminLoginScreen(),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpace.xl),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;

  const _SectionHeader({required this.title});

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final TextTheme textTheme = Theme.of(context).textTheme;

    return Padding(
      padding: const EdgeInsetsDirectional.symmetric(horizontal: AppSpace.xs),
      child: Text(
        title,
        style: textTheme.titleSmall?.copyWith(
          color: scheme.onSurfaceVariant,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _MoreMenuTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool useSecondaryAccent;

  const _MoreMenuTile({
    required this.icon,
    required this.label,
    required this.onTap,
    this.useSecondaryAccent = false,
  });

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final TextTheme textTheme = Theme.of(context).textTheme;

    final Color badgeBg =
        useSecondaryAccent ? scheme.secondaryContainer : scheme.primaryContainer;
    final Color badgeFg = useSecondaryAccent
        ? scheme.onSecondaryContainer
        : scheme.onPrimaryContainer;

    return ListTile(
      contentPadding: const EdgeInsetsDirectional.symmetric(
        horizontal: AppSpace.lg,
        vertical: AppSpace.xs,
      ),
      leading: CircleAvatar(
        backgroundColor: badgeBg,
        child: Icon(icon, color: badgeFg, size: 22),
      ),
      title: Text(
        label,
        style: textTheme.titleSmall?.copyWith(
          color: scheme.onSurface,
          fontWeight: FontWeight.w700,
        ),
      ),
      trailing: Icon(
        Icons.chevron_left_rounded,
        color: scheme.onSurfaceVariant,
      ),
      onTap: onTap,
    );
  }
}

class _ThemeModeSegmentedControl extends StatelessWidget {
  final ThemeMode selectedMode;
  final ValueChanged<ThemeMode> onChanged;

  const _ThemeModeSegmentedControl({
    required this.selectedMode,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;

    return SizedBox(
      width: double.infinity,
      child: SegmentedButton<ThemeMode>(
        showSelectedIcon: false,
        style: SegmentedButton.styleFrom(
          minimumSize: const Size(0, 48),
          padding: const EdgeInsetsDirectional.symmetric(
            horizontal: AppSpace.sm,
          ),
          selectedBackgroundColor: scheme.secondaryContainer,
          selectedForegroundColor: scheme.onSecondaryContainer,
          foregroundColor: scheme.onSurface,
        ),
        segments: const <ButtonSegment<ThemeMode>>[
          ButtonSegment<ThemeMode>(
            value: ThemeMode.light,
            icon: Icon(Icons.light_mode_outlined, size: 18),
            label: Text(
              'فاتح',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          ButtonSegment<ThemeMode>(
            value: ThemeMode.dark,
            icon: Icon(Icons.dark_mode_outlined, size: 18),
            label: Text(
              'داكن',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          ButtonSegment<ThemeMode>(
            value: ThemeMode.system,
            icon: Icon(Icons.brightness_auto_outlined, size: 18),
            label: Text(
              'تلقائي',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
        selected: <ThemeMode>{selectedMode},
        onSelectionChanged: (Set<ThemeMode> selection) {
          if (selection.isNotEmpty) {
            onChanged(selection.first);
          }
        },
      ),
    );
  }
}

/// Detailed settings screen allowing Light / Dark / System theme selection.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final TextTheme textTheme = Theme.of(context).textTheme;

    return Scaffold(
      backgroundColor: scheme.surface,
      appBar: AppBar(
        title: const Text('الإعدادات'),
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsetsDirectional.all(AppSpace.lg),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Selector<ThemeProvider, ThemeMode>(
              selector: (_, ThemeProvider tp) => tp.themeMode,
              builder: (BuildContext context, ThemeMode mode, Widget? _) {
                final ThemeProvider tp = context.read<ThemeProvider>();
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    const _SectionHeader(title: 'مظهر التطبيق'),
                    const SizedBox(height: AppSpace.sm),
                    Container(
                      padding: const EdgeInsetsDirectional.all(AppSpace.md),
                      decoration: BoxDecoration(
                        color: scheme.surfaceContainerLow,
                        borderRadius: BorderRadius.circular(AppRadius.card),
                        border: Border.all(color: scheme.outlineVariant),
                      ),
                      child: Column(
                        children: <Widget>[
                          _ThemeModeSegmentedControl(
                            selectedMode: mode,
                            onChanged: tp.setTheme,
                          ),
                          const SizedBox(height: AppSpace.md),
                          const Divider(height: 1),
                          _ThemeRadioOption(
                            value: ThemeMode.light,
                            groupValue: mode,
                            icon: Icons.light_mode_outlined,
                            title: 'الوضع الفاتح',
                            subtitle: 'مظهر نهاري ساطع للرؤية الواضحة',
                            onChanged: tp.setTheme,
                            textTheme: textTheme,
                          ),
                          const Divider(height: 1),
                          _ThemeRadioOption(
                            value: ThemeMode.dark,
                            groupValue: mode,
                            icon: Icons.dark_mode_outlined,
                            title: 'الوضع الداكن',
                            subtitle: 'مظهر ليلي مريح للعين مع خريطة داكنة',
                            onChanged: tp.setTheme,
                            textTheme: textTheme,
                          ),
                          const Divider(height: 1),
                          _ThemeRadioOption(
                            value: ThemeMode.system,
                            groupValue: mode,
                            icon: Icons.brightness_auto_outlined,
                            title: 'تلقائي حسب النظام',
                            subtitle: 'يتبع إعدادات المظهر في جهازك تلقائياً',
                            onChanged: tp.setTheme,
                            textTheme: textTheme,
                          ),
                        ],
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _ThemeRadioOption extends StatelessWidget {
  final ThemeMode value;
  final ThemeMode groupValue;
  final IconData icon;
  final String title;
  final String subtitle;
  final ValueChanged<ThemeMode> onChanged;
  final TextTheme textTheme;

  const _ThemeRadioOption({
    required this.value,
    required this.groupValue,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onChanged,
    required this.textTheme,
  });

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final bool isSelected = value == groupValue;

    return ListTile(
      contentPadding: const EdgeInsetsDirectional.symmetric(
        horizontal: AppSpace.sm,
        vertical: AppSpace.xs,
      ),
      leading: CircleAvatar(
        backgroundColor:
            isSelected ? scheme.secondaryContainer : scheme.surfaceContainer,
        child: Icon(
          icon,
          color: isSelected
              ? scheme.onSecondaryContainer
              : scheme.onSurfaceVariant,
        ),
      ),
      title: Text(
        title,
        style: textTheme.titleSmall?.copyWith(
          color: scheme.onSurface,
          fontWeight: FontWeight.w700,
        ),
      ),
      subtitle: Text(
        subtitle,
        style: textTheme.bodySmall?.copyWith(
          color: scheme.onSurfaceVariant,
        ),
      ),
      trailing: Radio<ThemeMode>(
        value: value,
        groupValue: groupValue,
        activeColor: scheme.primary,
        onChanged: (ThemeMode? next) {
          if (next != null) {
            onChanged(next);
          }
        },
      ),
      onTap: () => onChanged(value),
    );
  }
}
