import 'package:path/path.dart' as p;

import 'lib_sources.dart';

final _rawNow = RegExp(r'DateTime\.(now|timestamp)\b');
final _generated = RegExp(r'\.(g|freezed|config|module)\.dart$');

/// `<path>:<line>: ...` for each non-comment line reading the raw wall clock,
/// sorted. Text-level: no analyzer.
List<String> clockViolations(Map<String, String> sourcesByPath) {
  final out = <String>[];
  for (final e in sourcesByPath.entries) {
    if (!e.value.contains('DateTime.')) continue;
    final lines = e.value.split('\n');
    for (var i = 0; i < lines.length; i++) {
      if (lines[i].trimLeft().startsWith('//')) continue;
      if (_rawNow.hasMatch(lines[i])) {
        out.add(
          '${e.key}:${i + 1}: raw DateTime.now()/DateTime.timestamp(); '
          'use an injected Clock',
        );
      }
    }
  }
  return out..sort();
}

/// Reads `apps/*/lib` and `packages/*/lib` under [root], skipping generated
/// files and `lib/l10n/`.
Map<String, String> readClockSources(String root) => readLibSources(
  root,
  skip: (rel) => _generated.hasMatch(rel) || p.split(rel)[3] == 'l10n',
);
