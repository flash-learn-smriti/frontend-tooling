import 'package:agentctl/src/agents/domain/roles.dart';
import 'package:agentctl/src/agents/domain/step_brief.dart';
import 'package:agentctl/src/chain/domain/entities/budgets.dart';
import 'package:agentctl/src/plan/domain/spec.dart';
import 'package:agentctl/src/workspace/data/memory_file_store.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:test/test.dart';

import '../../support/plan_builders.dart';
import '../../support/recording_shell.dart';

const String _kTitle = '## Import these, never redeclare';

const String _kStepPath = 'docs/specs/topic/chains/01-a/01-01-a.md';

const String _kTestFile = 'packages/demo/test/src/new_behaviour_test.dart';

const String _kMocks =
    'class MockLogger extends Mock implements Logger {}\n'
    'class MockRepo extends Mock implements Repo {}\n';

Workspace _workspace() =>
    Workspace('/w', RecordingShell(), files: MemoryFileStore())
      ..write(
        'pubspec.yaml',
        'name: root\nworkspace:\n  - packages/demo\n  - packages/other\n'
            '  - packages/test_support\n',
      )
      ..write(
        'packages/demo/pubspec.yaml',
        'name: demo\ndev_dependencies:\n  test_support:\n',
      )
      ..write('packages/other/pubspec.yaml', 'name: other\n')
      ..write('packages/test_support/pubspec.yaml', 'name: test_support\n');

Step _writeStep(Workspace ws, {String testFile = _kTestFile}) {
  final String source =
      '---\nid: 01-01\npackages: [demo]\ntdd: strict\n'
      'tests:\n  - file: $testFile\n'
      '    cases:\n      - "it works (A1)"\n---\n'
      '# 01-01\n\n## Do\n\n- Add the behaviour.\n';
  ws.write(_kStepPath, source);
  return Step.parse(_kStepPath, source);
}

String _brief(Workspace ws, Step step, {String roleName = 'test-writer'}) =>
    stepContext(
      ws,
      planOf(<List<Step>>[
        <Step>[step],
      ]),
      step,
      role(roleName),
      budgets: const Budgets(),
    ).text;

String _section(String text) {
  final int start = text.indexOf(_kTitle);
  if (start < 0) {
    return '';
  }
  final int from = start + _kTitle.length;
  final int end = text.indexOf('\n## ', from);
  return text.substring(from, end < 0 ? text.length : end);
}

void main() {
  test('lists the shared doubles of test/support with a relative import', () {
    final Workspace ws = _workspace()
      ..write('packages/demo/test/support/mocks.dart', _kMocks);

    final String section = _section(_brief(ws, _writeStep(ws)));

    expect(section, contains('MockLogger'));
    expect(section, contains('MockRepo'));
    expect(section, contains("import '../support/mocks.dart';"));
  });

  test('lists a public top-level function of a support file', () {
    final Workspace ws = _workspace()
      ..write(
        'packages/demo/test/support/env.dart',
        'EnvConfig fakeEnvConfig() => EnvConfig();\n',
      );

    final String section = _section(_brief(ws, _writeStep(ws)));

    expect(section, contains('fakeEnvConfig'));
  });

  test('lists a double of flutter_test_config but not testExecutable', () {
    final Workspace ws = _workspace()
      ..write(
        'packages/demo/test/flutter_test_config.dart',
        'class FakeBuildContext extends Fake implements BuildContext {}\n'
            'Future<void> testExecutable(FutureOr<void> Function() testMain) '
            'async {}\n',
      );

    final String section = _section(_brief(ws, _writeStep(ws)));

    expect(section, contains('FakeBuildContext'));
    expect(section, isNot(contains('testExecutable')));
  });

  test('lists test_support functions with the package import', () {
    final Workspace ws = _workspace()
      ..write(
        'packages/test_support/lib/src/widgets/hover_at.dart',
        'Future<void> hoverAt() async {}\n',
      );

    final String section = _section(_brief(ws, _writeStep(ws)));

    expect(section, contains('hoverAt'));
    expect(
      section,
      contains("import 'package:test_support/test_support.dart';"),
    );
  });

  test('omits test_support when no step package depends on it', () {
    final Workspace ws = _workspace()
      ..write('packages/demo/pubspec.yaml', 'name: demo\n')
      ..write('packages/demo/test/support/mocks.dart', _kMocks)
      ..write(
        'packages/test_support/lib/src/widgets/hover_at.dart',
        'Future<void> hoverAt() async {}\n',
      );

    final String section = _section(_brief(ws, _writeStep(ws)));

    expect(section, contains('MockLogger'));
    expect(section, isNot(contains('hoverAt')));
    expect(section, isNot(contains('package:test_support')));
  });

  test('does not list private names or main', () {
    final Workspace ws = _workspace()
      ..write(
        'packages/demo/test/support/mocks.dart',
        'class MockLogger extends Mock implements Logger {}\n'
            'class _MockHidden extends Mock implements Hidden {}\n'
            'void _helper() {}\n'
            'void main() {}\n',
      );

    final String section = _section(_brief(ws, _writeStep(ws)));

    expect(section, contains('MockLogger'));
    expect(section, isNot(contains('_MockHidden')));
    expect(section, isNot(contains('_helper')));
    expect(section, isNot(contains('`main`')));
  });

  test('does not list a support file of a package outside the step', () {
    final Workspace ws = _workspace()
      ..write('packages/demo/test/support/mocks.dart', _kMocks)
      ..write(
        'packages/other/test/support/other_mocks.dart',
        'class MockElsewhere extends Mock implements Elsewhere {}\n',
      );

    final String section = _section(_brief(ws, _writeStep(ws)));

    expect(section, contains('MockLogger'));
    expect(section, isNot(contains('MockElsewhere')));
    expect(section, isNot(contains('other_mocks.dart')));
  });

  test('has no section when there are no support files', () {
    final Workspace ws = _workspace();

    expect(_brief(ws, _writeStep(ws)), isNot(contains(_kTitle)));
  });

  test('the implementer brief has no such section', () {
    final Workspace ws = _workspace()
      ..write('packages/demo/test/support/mocks.dart', _kMocks);
    final Step step = _writeStep(ws);

    expect(_brief(ws, step), contains(_kTitle));
    expect(_brief(ws, step, roleName: 'implementer'), isNot(contains(_kTitle)));
  });

  test('imports from the package test dir when the step has no test there', () {
    final Workspace ws = _workspace()
      ..write('packages/demo/test/support/mocks.dart', _kMocks);
    final Step step = _writeStep(
      ws,
      testFile: 'packages/other/test/new_behaviour_test.dart',
    );

    expect(
      _section(_brief(ws, step)),
      contains("import 'support/mocks.dart';"),
    );
  });
}
