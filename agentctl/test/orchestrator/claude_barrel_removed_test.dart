import 'dart:io';

import 'package:test/test.dart';

// lint-allow: smriti/test-mirror — repo layout: the removed orchestrator barrel stays absent
void main() {
  test('the orchestrator/claude.dart barrel is gone (D15)', () {
    expect(File('lib/src/orchestrator/claude.dart').existsSync(), isFalse);
  });
}
