import 'dart:io';

import 'package:agentctl/src/plan/domain/spec.dart';
import 'package:agentctl/src/plan/domain/step_rules.dart';
import 'package:agentctl/src/workspace/data/memory_file_store.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:test/test.dart';

import '../../support/plan_builders.dart';
import '../../support/recording_shell.dart';

const String _kFirst = 'docs/specs/topic/chains/01-a/01-01-a.md';
const String _kSecond = 'docs/specs/topic/chains/01-a/01-02-a.md';
const String _kOtherChain = 'docs/specs/topic/chains/02-a/02-01-a.md';

Step _step(String path, String id, [String carries = '']) => Step.parse(
  path,
  '---\nid: $id\ntitle: t\npackages: [design]\ntdd: strict\n$carries---\n'
  '# $id\n',
);

String _carry(String rule, String clearedBy, {String file = 'a.dart'}) =>
    'carries:\n'
    '  - {rule: $rule, file: packages/design/lib/$file, '
    'cleared_by: $clearedBy}\n';

List<String> _issues(String carries) {
  final Workspace ws = Workspace(
    '/w',
    RecordingShell(),
    files: MemoryFileStore(),
  )..write('packages/design/pubspec.yaml', 'name: design\nversion: 0.1.0\n');
  final Step first = _step(_kFirst, '01-01', carries);
  final Plan plan = planOf(<List<Step>>[
    <Step>[first, _step(_kSecond, '01-02')],
    <Step>[_step(_kOtherChain, '02-01')],
  ]);
  return stepIssues(
    ws,
    plan,
    first,
    expectedId: '01-01',
  ).where((String i) => i.contains('carries')).toList();
}

void main() {
  group('Step carries accessor', () {
    test('reads rule, file and cleared_by of each entry', () {
      final Step step = _step(
        _kFirst,
        '01-01',
        'carries:\n'
            '  - {rule: avoid_unused_constructor_parameters, '
            'file: packages/x/lib/y.dart, cleared_by: 05-03}\n'
            '  - {rule: smriti/clock, file: packages/x/lib/z.dart, '
            'cleared_by: "05-04"}\n',
      );

      expect(step.carries, hasLength(2));
      expect(step.carries.first.rule, 'avoid_unused_constructor_parameters');
      expect(step.carries.first.file, 'packages/x/lib/y.dart');
      expect(step.carries.first.clearedBy, '05-03');
      expect(step.carries.last.rule, 'smriti/clock');
      expect(step.carries.last.clearedBy, '05-04');
    });

    test('is empty without a carries: key', () {
      expect(_step(_kFirst, '01-01').carries, isEmpty);
    });
  });

  group('carries validation in stepIssues', () {
    test('accepts an analyzer rule cleared by a later step in the same '
        'chain', () {
      expect(
        _issues(_carry('avoid_unused_constructor_parameters', '01-02')),
        isEmpty,
      );
    });

    test('accepts a custom lint rule cleared by a step in a later chain', () {
      expect(_issues(_carry('smriti/clock', '02-01')), isEmpty);
    });

    test('rejects a cleared_by that is no step of the topic', () {
      final List<String> out = _issues(
        _carry('avoid_unused_constructor_parameters', '09-09'),
      );

      expect(out, hasLength(1));
      expect(out.single, startsWith('$_kFirst: '));
      expect(out.single, contains('carries:'));
      expect(out.single, contains('09-09'));
    });

    test('rejects a cleared_by that is the step itself', () {
      final List<String> out = _issues(
        _carry('avoid_unused_constructor_parameters', '01-01'),
      );

      expect(out, hasLength(1));
      expect(out.single, contains('01-01'));
      expect(out.single, contains('later'));
    });

    test('rejects a cleared_by that is an earlier step', () {
      final Workspace ws =
          Workspace('/w', RecordingShell(), files: MemoryFileStore())..write(
            'packages/design/pubspec.yaml',
            'name: design\nversion: 0.1.0\n',
          );
      final Step second = _step(
        _kSecond,
        '01-02',
        _carry('avoid_unused_constructor_parameters', '01-01'),
      );
      final Plan plan = planOf(<List<Step>>[
        <Step>[_step(_kFirst, '01-01'), second],
      ]);

      final List<String> out = stepIssues(
        ws,
        plan,
        second,
        expectedId: '01-02',
      ).where((String i) => i.contains('carries')).toList();

      expect(out, hasLength(1));
      expect(out.single, contains('01-01'));
      expect(out.single, contains('later'));
    });

    test('rejects a rule that is neither an analyzer nor a custom lint '
        'id', () {
      final List<String> out = _issues(_carry('not_a_real_rule', '01-02'));

      expect(out, hasLength(1));
      expect(out.single, contains('carries:'));
      expect(out.single, contains('not_a_real_rule'));
    });

    test('rejects an entry missing a field', () {
      final List<String> out = _issues(
        'carries:\n  - {rule: smriti/clock, cleared_by: 01-02}\n',
      );

      expect(out, hasLength(1));
      expect(out.single, contains('file'));
    });

    test('rejects a carries: that is not a list of entries', () {
      expect(_issues('carries: nope\n'), hasLength(1));
    });
  });

  test('docs/guides/planning.md documents carries: and cleared_by', () {
    final String text = File('../../docs/guides/planning.md')
        .readAsStringSync();
    final int step = text.indexOf('## Step files');
    expect(step, isNonNegative);
    final String section = text.substring(step);

    expect(section, contains('carries:'));
    expect(section, contains('cleared_by'));
    expect(section, contains('rule:'));
  }, skip: !File('../../docs/guides/planning.md').existsSync());
}
