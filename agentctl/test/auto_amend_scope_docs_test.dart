import 'dart:io';

import 'package:test/test.dart';

import 'support/host_docs.dart';

final bool _kHasPlanning = hostDoc('docs/guides/planning.md') != null;

// lint-allow: smriti/test-mirror — docs/guides/planning.md and config.yaml, not one lib file
void main() {
  test('docs/guides/planning.md documents auto_amend_scope', () {
    final String planning = hostDocText('docs/guides/planning.md');

    expect(planning, contains('auto_amend_scope'));
  }, skip: !_kHasPlanning);

  test('docs/workflow/workflow_amendment.md describes the scope-only path', () {
    final String note = File('../docs/workflow/workflow_amendment.md')
        .readAsStringSync();

    expect(note, contains('auto_amend_scope'));
  });
}
