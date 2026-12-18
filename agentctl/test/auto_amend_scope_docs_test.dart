import 'dart:io';

import 'package:test/test.dart';

// lint-allow: smriti/test-mirror — docs/guides/planning.md and config.yaml, not one lib file
void main() {
  test('docs/guides/planning.md documents auto_amend_scope', () {
    final String planning = File('../../docs/guides/planning.md')
        .readAsStringSync();

    expect(planning, contains('auto_amend_scope'));
  });

  test('docs/workflow/workflow_amendment.md describes the scope-only path', () {
    final String note = File('../../docs/workflow/workflow_amendment.md')
        .readAsStringSync();

    expect(note, contains('auto_amend_scope'));
  });
}
