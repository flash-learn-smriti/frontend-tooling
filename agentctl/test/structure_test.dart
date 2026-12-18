import 'dart:io';

import 'package:agentctl/src/core/layout/construction_rules.dart';
import 'package:agentctl/src/core/layout/direct_io_rules.dart';
import 'package:agentctl/src/core/layout/layout_rules.dart';
import 'package:agentctl/src/core/layout/line_cap.dart';
import 'package:test/test.dart';

final Map<String, String> _kSources = <String, String>{
  for (final FileSystemEntity f in Directory('lib').listSync(recursive: true))
    if (f is File && f.path.endsWith('.dart'))
      f.path.replaceAll(r'\', '/'): f.readAsStringSync(),
};

void _expectNone(List<String> issues) =>
    expect(issues, isEmpty, reason: issues.join('\n'));

// lint-allow: smriti/test-mirror — lib-wide structure, import and placement rules
void main() {
  test('lib has no import issues (A9)', () {
    _expectNone(importIssues(_kSources));
  });

  test('lib has no placement issues (A9)', () {
    _expectNone(placementIssues(_kSources.keys));
  });

  test('no hand-written lib file is over the line cap (A11)', () {
    final Map<String, int> counts = <String, int>{
      for (final MapEntry<String, String> e in _kSources.entries)
        e.key: '\n'.allMatches(e.value).length,
    };
    _expectNone(lineCapIssues(counts));
  });

  test('no lib file outside data/, core/di/ and the entry points constructs an '
      'adapter (A8)', () {
    _expectNone(constructionIssues(_kSources));
  });

  test('no lib file outside workspace/data touches dart:io files or '
      'DateTime.now (A7)', () {
    _expectNone(directIoIssues(_kSources));
  });
}
