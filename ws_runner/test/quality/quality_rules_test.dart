import 'dart:io';

import 'package:test/test.dart';
import 'package:ws_runner/src/commands/quality_command.dart';
import 'package:ws_runner/src/quality/quality_rules.dart';

void main() {
  test('--list prints exactly the quality rule ids, no more', () async {
    final StringBuffer out = StringBuffer();
    final Directory root = Directory.systemTemp.createTempSync('ws-rules-');
    addTearDown(() => root.deleteSync(recursive: true));

    expect(
      await runQuality(root.path, out: out, err: StringBuffer(), list: true),
      0,
    );

    final List<String> listed = out.toString().trim().split('\n')..sort();
    final List<String> expected = qualityRuleIds.toList()..sort();
    expect(listed, expected);
    expect(listed, isNot(contains(qualityIgnoreId)));
  });

  test('quality-ignore is not a selectable rule', () async {
    final StringBuffer err = StringBuffer();
    final Directory root = Directory.systemTemp.createTempSync('ws-rules-');
    addTearDown(() => root.deleteSync(recursive: true));

    expect(
      await runQuality(
        root.path,
        out: StringBuffer(),
        err: err,
        rules: <String>[qualityIgnoreId],
      ),
      2,
    );
    expect(err.toString(), contains(qualityIgnoreId));
  });
}
