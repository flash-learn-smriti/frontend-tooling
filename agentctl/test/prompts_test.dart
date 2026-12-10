import 'dart:io';

import 'package:test/test.dart';

String _prompt(String name) {
  final File file = File('prompts/$name.md');
  return file.existsSync() ? file.readAsStringSync() : '';
}

// lint-allow: smriti/test-mirror — checks the prompt markdown files, which have no lib mirror
void main() {
  group('prompts', () {
    test('the implementer prompt asks for no version bump (A19)', () {
      final String text = _prompt('implementer');

      expect(text, isNotEmpty);
      expect(text, isNot(contains('version bump')));
    });

    test('the implementer prompt runs precheck before finishing', () {
      final String text = _prompt('implementer');

      expect(text, contains('agentctl.dart precheck <topic> <step>'));
    });

    test('the test-writer prompt asks for no pubspec change and disputes a '
        'missing fuzz_support (A19)', () {
      final String text = _prompt('test-writer');

      expect(text, contains('fuzz_support'));
      expect(text, isNot(contains('`pubspec.yaml` bullets')));
      expect(text, isNot(contains('version bump')));
      expect(text, contains('`test_dispute` naming it'));
    });

    test('the quality reviewer does not judge version bumps (A19)', () {
      final String text = _prompt('quality-reviewer');

      expect(text, isNotEmpty);
      expect(text, isNot(contains('version bumps')));
    });

    test('the arbiter rules a dispute over an undeclared dependency from the '
        "step's deps: (A19)", () {
      final String text = _prompt('arbiter');

      expect(text, contains('its `deps:` does not declare'));
      expect(text, contains('spec_wrong'));
    });

    test('the plan-amender prompt names the 40-line cap, its editable keys '
        'and cannot_amend (A19)', () {
      final String text = _prompt('plan-amender');

      expect(text, contains('40 changed lines'));
      for (final String phrase in <String>[
        '`tests:` cases',
        '`deps:`',
        '`files:`',
        '`passes_at_red:`',
        '`stubs:`',
        'only gain entries',
        'cannot_amend',
      ]) {
        expect(text, contains(phrase));
      }
    });

    test('the plan-amender prompt is not empty and never holds the stub '
        'marker (A19)', () {
      final String text = _prompt('plan-amender');

      expect(text, isNotEmpty);
      expect(
        text,
        isNot(
          contains(
            'tdd-'
            'stub',
          ),
        ),
      );
    });

    test('the arbiter prompt sends spec_wrong to the plan-amender and no '
        'longer has a human fix the spec (A19)', () {
      final String text = _prompt('arbiter');

      expect(text, contains('plan-amender'));
      expect(text, isNot(contains('a human fixes the spec')));
    });

    test('the arbiter prompt rules a gate dispute spec_wrong only when '
        'files: or passes_at_red: grow (A19)', () {
      final String text = _prompt('arbiter');

      expect(text, contains('## Gate disputes'));
      expect(text, contains('`passes_at_red:`'));
      expect(text, contains('`files:`'));
    });

    test('the fixer prompt names outside_files and disputes a file the Do '
        'list forces to change (A19)', () {
      final String text = _prompt('fixer');

      expect(text, contains('outside_files'));
      expect(text, contains('test_dispute'));
    });

    test('the fixer prompt names stub_drift and postconditions (A31)', () {
      final String text = _prompt('fixer');

      expect(text, contains('stub_drift'));
      expect(text, contains('postconditions'));
    });

    for (final String name in <String>['quality-reviewer', 'spec-reviewer']) {
      test('the $name prompt asks for a rule per finding (#920)', () {
        final String text = _prompt(name).replaceAll(RegExp(r'\s+'), ' ');

        expect(text, contains('`rule`'));
        expect(text, contains('`judgment`'));
        expect(text, contains('smriti/<id>'));
        expect(text, contains('A shipped id here means that rule has a bug.'));
      });
    }

    test('the test-writer prompt disputes cases an earlier step already made '
        'pass (A19)', () {
      final String text = _prompt('test-writer');

      expect(text, contains('already_passing'));
      expect(text, contains('earlier step'));
    });
  });
}
