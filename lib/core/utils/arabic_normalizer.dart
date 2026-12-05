/// Utilities for normalizing Arabic and Latin text queries in landmark search.
///
/// Strips Arabic diacritics (Tashkeel) and Tatweel, unifies common Arabic
/// letter variants (`أ/إ/آ/ٱ` → `ا`, `ة` → `ه`, `ى` → `ي`, `ؤ` → `و`, `ئ` → `ي`),
/// lowercases Latin characters, and collapses repeated whitespace.
abstract final class ArabicNormalizer {
  static final RegExp _diacriticsRegex = RegExp(
    r'[\u064B-\u065F\u0670\u06D6-\u06ED\u0640]',
  );
  static final RegExp _alefVariantsRegex = RegExp(r'[أإآٱ]');
  static final RegExp _whitespaceRegex = RegExp(r'\s+');

  /// Normalizes [input] for forgiving Arabic & bilingual substring matching.
  static String normalize(String input) {
    final String trimmed = input.trim().toLowerCase();
    if (trimmed.isEmpty) return '';

    final String stripped = trimmed.replaceAll(_diacriticsRegex, '');
    final String unified = stripped
        .replaceAll(_alefVariantsRegex, 'ا')
        .replaceAll('ة', 'ه')
        .replaceAll('ى', 'ي')
        .replaceAll('ؤ', 'و')
        .replaceAll('ئ', 'ي');

    return unified.replaceAll(_whitespaceRegex, ' ').trim();
  }

  /// Returns `true` when [rawQuery] represents one of the built-in default
  /// location field placeholders rather than a typed landmark filter.
  static bool isLocationPlaceholder(String rawQuery) {
    final String trimmed = rawQuery.trim();
    return trimmed == 'موقعي الحالي' ||
        trimmed.startsWith('موقعي الحالي (') ||
        trimmed == 'موقع مختار من الخريطة';
  }

  /// Returns the normalized search query, or `''` if [rawQuery] is a built-in
  /// location placeholder.
  static String effectiveQuery(String rawQuery) {
    if (isLocationPlaceholder(rawQuery)) return '';
    return normalize(rawQuery);
  }
}
