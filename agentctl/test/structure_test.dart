import 'dart:io';

import 'package:agentctl/src/core/layout/layout_rules.dart';
import 'package:agentctl/src/core/layout/line_cap.dart';
import 'package:test/test.dart';

/// Every `.dart` file under `lib/`, keyed by package-relative posix path.
final _sources = {
  for (final f in Directory('lib').listSync(recursive: true))
    if (f is File && f.path.endsWith('.dart'))
      f.path.replaceAll(r'\', '/'): f.readAsStringSync(),
};

void _expectNone(List<String> issues) =>
    expect(issues, isEmpty, reason: issues.join('\n'));

void main() {
  test('lib has no import issues (A9)', () {
    _expectNone(importIssues(_sources));
  });

  test('lib has no placement issues (A9)', () {
    _expectNone(placementIssues(_sources.keys));
  });

  test('no lib file is over the line cap off the allowlist and no allowlist '
      'entry is stale (A9)', () {
    final counts = {
      for (final e in _sources.entries) e.key: '\n'.allMatches(e.value).length,
    };
    _expectNone(lineCapIssues(counts, allowlist: lineCapAllowlist));
  });
}
