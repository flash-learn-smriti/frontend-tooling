import 'dart:io';

import 'package:test/test.dart';

String _prompt(String name) => File('prompts/$name.md').readAsStringSync();

void main() {
  group('prompts', () {
    test('the implementer prompt asks for no version bump (A19)', () {
      final text = _prompt('implementer');

      expect(text, isNotEmpty);
      expect(text, isNot(contains('version bump')));
    });

    test('the test-writer prompt asks for no pubspec change and disputes a '
        'missing fuzz_support (A19)', () {
      final text = _prompt('test-writer');

      expect(text, contains('fuzz_support'));
      expect(text, isNot(contains('`pubspec.yaml` bullets')));
      expect(text, isNot(contains('version bump')));
      expect(text, contains('`test_dispute` naming it'));
    });

    test('the quality reviewer does not judge version bumps (A19)', () {
      final text = _prompt('quality-reviewer');

      expect(text, isNotEmpty);
      expect(text, isNot(contains('version bumps')));
    });

    test('the arbiter rules a dispute over an undeclared dependency from the '
        "step's deps: (A19)", () {
      final text = _prompt('arbiter');

      expect(text, contains('its `deps:` does not declare'));
      expect(text, contains('spec_wrong'));
    });
  });
}
