import 'dart:io';
import 'package:flutter_test/flutter_test.dart';

String _stripDartComments(String source) {
  final StringBuffer out = StringBuffer();
  int i = 0;
  while (i < source.length) {
    if (i + 1 < source.length && source[i] == '/' && source[i + 1] == '/') {
      while (i < source.length && source[i] != '\n') {
        i++;
      }
      continue;
    }
    if (i + 1 < source.length && source[i] == '/' && source[i + 1] == '*') {
      i += 2;
      while (i + 1 < source.length &&
          !(source[i] == '*' && source[i + 1] == '/')) {
        if (source[i] == '\n') {
          out.write('\n');
        }
        i++;
      }
      i += 2;
      continue;
    }
    out.write(source[i]);
    i++;
  }
  return out.toString();
}

List<String> _findCallViolations({
  required String stripped,
  required String original,
  required String filePath,
  required String callPrefix,
  required RegExp argViolationPattern,
}) {
  final List<String> hits = <String>[];
  int start = 0;
  while (true) {
    final int idx = stripped.indexOf(callPrefix, start);
    if (idx == -1) break;
    // Ensure word boundary before callPrefix (not e.g. PositionedDirectional).
    if (idx > 0 && RegExp(r'[A-Za-z0-9_.]').hasMatch(stripped[idx - 1])) {
      start = idx + callPrefix.length;
      continue;
    }
    int depth = 1;
    int j = idx + callPrefix.length;
    while (j < stripped.length && depth > 0) {
      final String ch = stripped[j];
      if (ch == '(') {
        depth++;
      } else if (ch == ')') {
        depth--;
      }
      j++;
    }
    final String args = stripped.substring(idx + callPrefix.length, j);
    if (argViolationPattern.hasMatch(args)) {
      final int line = '\n'.allMatches(original.substring(0, idx)).length + 1;
      hits.add('$filePath:$line uses physical left/right in $callPrefix...)');
    }
    start = j;
  }
  return hits;
}

void main() {
  test('All lib/**/*.dart files strictly use RTL-logical directional APIs', () {
    final Directory libDir = Directory('lib');
    expect(libDir.existsSync(), isTrue, reason: 'lib directory must exist');

    final RegExp tokenPattern = RegExp(
      r'\b(EdgeInsets\.fromLTRB|'
      r'Alignment\.(?:centerLeft|centerRight|topLeft|topRight|bottomLeft|bottomRight)|'
      r'TextAlign\.(?:left|right))\b',
    );
    final RegExp leftOrRightNamedArg = RegExp(r'\b(?:left|right)\s*:');

    final List<String> violations = <String>[];
    final List<File> dartFiles = libDir
        .listSync(recursive: true)
        .whereType<File>()
        .where((File f) => f.path.endsWith('.dart'))
        .toList()
      ..sort((File a, File b) => a.path.compareTo(b.path));

    expect(dartFiles, isNotEmpty);

    for (final File file in dartFiles) {
      final String original = file.readAsStringSync();
      final String stripped = _stripDartComments(original);

      for (final RegExpMatch match in tokenPattern.allMatches(stripped)) {
        final int line =
            '\n'.allMatches(original.substring(0, match.start)).length + 1;
        violations.add('${file.path}:$line uses ${match.group(0)}');
      }

      violations.addAll(
        _findCallViolations(
          stripped: stripped,
          original: original,
          filePath: file.path,
          callPrefix: 'EdgeInsets.only(',
          argViolationPattern: leftOrRightNamedArg,
        ),
      );
      violations.addAll(
        _findCallViolations(
          stripped: stripped,
          original: original,
          filePath: file.path,
          callPrefix: 'Positioned(',
          argViolationPattern: leftOrRightNamedArg,
        ),
      );
    }

    expect(
      violations,
      isEmpty,
      reason: 'Physical directional APIs found in lib/:\n${violations.join('\n')}',
    );
  });
}
