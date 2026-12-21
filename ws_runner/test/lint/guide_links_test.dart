import 'dart:io';

import 'package:test/test.dart';
import 'package:ws_runner/ws_runner.dart';

final RegExp _kGuideForm = RegExp(r'^docs/guides/([^/#]+\.md)#(.+)$');
final RegExp _kHeading = RegExp(r'^#{1,6}\s+(.*?)\s*$');

void _expectResolves(String owner, String guide) {
  final RegExpMatch? m = _kGuideForm.firstMatch(guide);
  expect(
    m,
    isNotNull,
    reason: '$owner guide "$guide" is not docs/guides/<file>.md#<Heading>',
  );
  final String? hostRoot = Platform.environment['WS_ROOT'];
  if (hostRoot == null || !Directory('$hostRoot/docs/guides').existsSync()) {
    return;
  }
  final File file = File('$hostRoot/docs/guides/${m!.group(1)}');
  expect(
    file.existsSync(),
    isTrue,
    reason: '$owner guide file ${m.group(1)} is missing',
  );
  final List<String> headings = <String>[
    for (final String line in file.readAsLinesSync())
      if (_kHeading.firstMatch(line) case final RegExpMatch h) h.group(1)!,
  ];
  expect(
    headings,
    contains(m.group(2)),
    reason:
        '$owner guide anchor "${m.group(2)}" is not a heading of ${m.group(1)}',
  );
}

// lint-allow: smriti/test-mirror — checks every rule's guide anchor against the host's docs/guides when WS_ROOT names one, not one lib file
void main() {
  test('lintAllowGuide resolves', () {
    _expectResolves('lint-allow', lintAllowGuide);
  });

  for (final LintRule rule in defaultLintRules()) {
    test('${rule.id} guide resolves', () {
      _expectResolves(rule.id, rule.guide);
    });
  }
}
