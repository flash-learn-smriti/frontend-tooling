import 'dart:io';

import 'package:agentctl/src/plan/domain/amendment_rules.dart';
import 'package:agentctl/src/plan/domain/spec.dart';
import 'package:agentctl/src/plan/domain/step_rules.dart';
import 'package:agentctl/src/workspace/data/memory_file_store.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:test/test.dart';

import '../../support/plan_builders.dart';
import '../../support/recording_shell.dart';

const String _kPath = 'docs/specs/topic/chains/01-a/01-01-a.md';

Step _step(String removes) =>
    Step.parse(_kPath, '---\nid: 01-01\n$removes---\n# 01-01\n');

String _shape(String found) =>
    '$_kPath: removes: only tests:, ponytails: and files: lists of strings '
    '(found $found)';

List<String> _issues(String removes) {
  final Workspace ws = Workspace(
    '/w',
    RecordingShell(),
    files: MemoryFileStore(),
  )..write('packages/design/pubspec.yaml', 'name: design\nversion: 0.1.0\n');
  final Step step = _step('packages: [design]\ntdd: strict\n$removes');
  return stepIssues(
    ws,
    planOf(<List<Step>>[
      <Step>[step],
    ]),
    step,
    expectedId: '01-01',
  ).where((String i) => i.contains('removes:')).toList();
}

void main() {
  test('docs/guides/planning.md documents removes: with tests: and '
      'ponytails:', () {
    final File guide = File('../../docs/guides/planning.md');
    final String text = guide.readAsStringSync();
    final int step = text.indexOf('## Step files');
    expect(step, isNonNegative);
    final String section = text.substring(step);

    expect(section, contains('removes:'));
    expect(section, contains('tests:'));
    expect(section, contains('ponytails:'));
    expect(section, contains('smriti/deleted-tests'));
    expect(section, contains('smriti/ponytail-removed'));

    final int bullet = section.indexOf('- **`removes:`**');
    expect(bullet, isNonNegative);
    final int next = section.indexOf('\n- ', bullet + 1);
    expect(section.substring(bullet, next), contains('files:'));
  }, skip: !File('../../docs/guides/planning.md').existsSync());

  group('Step removes accessors', () {
    test('read the tests and ponytails lists', () {
      final Step step = _step('''
removes:
  tests: ["old case", "old group"]
  ponytails: ["only on web", "legacy path"]
''');
      expect(step.removesTests, <String>['old case', 'old group']);
      expect(step.removesPonytails, <String>['only on web', 'legacy path']);
    });

    test('are empty without a removes: key', () {
      final Step step = _step('title: x\n');
      expect(step.removesTests, isEmpty);
      expect(step.removesPonytails, isEmpty);
    });

    test('are empty for the list that is absent', () {
      final Step step = _step('removes:\n  tests: ["only tests"]\n');
      expect(step.removesTests, <String>['only tests']);
      expect(step.removesPonytails, isEmpty);
    });

    test('read the files list, empty without it', () {
      final Step step = _step('removes:\n  files: ["a_test.dart"]\n');
      expect(step.removesFiles, <String>['a_test.dart']);
      expect(_step('title: x\n').removesFiles, isEmpty);
    });

    test('are empty when removes: is not a map', () {
      final Step step = _step('removes: [a, b]\n');
      expect(step.removesTests, isEmpty);
      expect(step.removesPonytails, isEmpty);
    });
  });

  group('removes: shape rule', () {
    test('accepts tests: and ponytails: lists of strings', () {
      expect(
        _issues('removes:\n  tests: ["a case"]\n  ponytails: ["a reason"]\n'),
        isEmpty,
      );
    });

    test('accepts either list alone, empty lists, and no removes:', () {
      expect(_issues('removes:\n  tests: ["a case"]\n'), isEmpty);
      expect(_issues('removes:\n  ponytails: ["a reason"]\n'), isEmpty);
      expect(_issues('removes:\n  tests: []\n  ponytails: []\n'), isEmpty);
      expect(_issues(''), isEmpty);
    });

    test('rejects a removes: that is not a map', () {
      expect(
        _issues('removes: [a case]\n'),
        equals(<String>[_shape('removes')]),
      );
    });

    test('rejects an unknown key, naming it', () {
      expect(
        _issues('removes:\n  tests: ["a"]\n  screens: ["b"]\n'),
        equals(<String>[_shape('screens')]),
      );
    });

    test('accepts a files: list of strings, alone or with the others', () {
      expect(_issues('removes:\n  files: ["a_test.dart"]\n'), isEmpty);
      expect(
        _issues(
          'removes:\n  tests: ["a case"]\n  ponytails: ["a reason"]\n'
          '  files: ["a_test.dart"]\n',
        ),
        isEmpty,
      );
    });

    test('rejects a files: value that is not a list of strings', () {
      expect(
        _issues('removes:\n  files: "a_test.dart"\n'),
        equals(<String>[_shape('files')]),
      );
      expect(
        _issues('removes:\n  files: [1]\n'),
        equals(<String>[_shape('files')]),
      );
    });

    test('rejects a list key that is not a list of strings', () {
      expect(
        _issues('removes:\n  tests: "a case"\n'),
        equals(<String>[_shape('tests')]),
      );
      expect(
        _issues('removes:\n  ponytails: [1, 2]\n'),
        equals(<String>[_shape('ponytails')]),
      );
    });

    test('names every bad key once', () {
      expect(_issues('removes:\n  tests: 3\n  ponytails: 4\n'), hasLength(2));
    });
  });

  group('removes: is amendable', () {
    test('amendableKeys holds removes', () {
      expect(amendableKeys, contains('removes'));
    });

    test('a changed removes: is no amended-key issue', () {
      final Step before = _step('removes:\n  tests: ["a"]\n');
      final Step after = _step('removes:\n  tests: ["a", "b"]\n');
      expect(amendedKeyIssues(before, after), isEmpty);
    });

    test('adding or dropping removes: is no amended-key issue', () {
      final Step none = _step('title: x\n');
      final Step some = _step('title: x\nremoves:\n  ponytails: ["p"]\n');
      expect(amendedKeyIssues(none, some), isEmpty);
      expect(amendedKeyIssues(some, none), isEmpty);
    });
  });
}
