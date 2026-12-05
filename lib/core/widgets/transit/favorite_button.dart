import 'package:flutter/material.dart';
import '../../services/local_favorites_service.dart';
import '../../theme/app_motion.dart';
import '../../theme/app_tokens.dart';

/// Scoped favorite toggle button that listens directly to [LocalFavoritesService]
/// so tapping a heart icon only rebuilds this button rather than parent screens or maps.
class FavoriteButton extends StatelessWidget {
  final String lineId;
  final String? lineCode;
  final Color? activeColor;
  final LocalFavoritesService? service;

  const FavoriteButton({
    super.key,
    required this.lineId,
    this.lineCode,
    this.activeColor,
    this.service,
  });

  @override
  Widget build(BuildContext context) {
    final LocalFavoritesService favService =
        service ?? LocalFavoritesService.instance;
    final ColorScheme scheme = Theme.of(context).colorScheme;

    return ListenableBuilder(
      listenable: favService,
      builder: (BuildContext context, Widget? _) {
        final bool isFavorite = favService.isFavorite(
          lineId,
          lineCode: lineCode,
        );
        final String label =
            isFavorite ? 'إزالة من المفضلة' : 'إضافة إلى المفضلة';

        return Semantics(
          button: true,
          toggled: isFavorite,
          label: label,
          hint: 'إضافة أو إزالة خط الباص من قائمة المفضلة',
          excludeSemantics: true,
          child: IconButton(
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            tooltip: label,
            onPressed: () {
              favService.toggleFavorite(lineId, lineCode: lineCode);
            },
            icon: AnimatedSwitcher(
              duration: AppMotion.press(context),
              switchInCurve: AppCurves.enter,
              switchOutCurve: AppCurves.exit,
              transitionBuilder: (Widget child, Animation<double> anim) {
                return ScaleTransition(scale: anim, child: child);
              },
              child: Icon(
                isFavorite
                    ? Icons.favorite_rounded
                    : Icons.favorite_border_rounded,
                key: ValueKey<bool>(isFavorite),
                color: isFavorite
                    ? (activeColor ?? scheme.error)
                    : scheme.onSurfaceVariant,
                size: 24,
              ),
            ),
          ),
        );
      },
    );
  }
}
