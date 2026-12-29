import 'package:agentctl/src/agents/domain/roles.dart';
import 'package:agentctl/src/agents/domain/step_brief.dart';
import 'package:agentctl/src/chain/domain/entities/budgets.dart';
import 'package:agentctl/src/plan/domain/spec.dart';
import 'package:agentctl/src/workspace/data/memory_file_store.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:test/test.dart';

import '../../support/plan_builders.dart';
import '../../support/recording_shell.dart';

const String _kStepPath = 'docs/specs/topic/chains/01-a/01-01-a.md';

const String _kTestPath = 'packages/demo/test/new_behaviour_test.dart';

const String _kTestBody = "void main() {\n  test('frozen', () {});\n}\n";

Workspace _workspace() =>
    Workspace('/w', RecordingShell(), files: MemoryFileStore())
      ..write('pubspec.yaml', 'name: root\nworkspace:\n  - packages/demo\n')
      ..write('packages/demo/pubspec.yaml', 'name: demo\n');

Step _writeStep(Workspace ws, {String extra = ''}) {
  final String source =
      '---\nid: 01-01\npackages: [demo]\ntdd: strict\n'
      'tests:\n  - file: $_kTestPath\n'
      '    cases:\n      - "it works (A1)"\n'
      '$extra---\n'
      '# 01-01\n\n## Do\n\n- Add a thing.\n';
  ws.write(_kStepPath, source);
  return Step.parse(_kStepPath, source);
}

String _brief(Workspace ws, Step step, String roleName) => stepContext(
  ws,
  planOf(<List<Step>>[
    <Step>[step],
  ]),
  step,
  role(roleName),
  budgets: const Budgets(),
).text;

void main() {
  test('the implementer brief inlines the frozen test file that exists', () {
    final Workspace ws = _workspace()..write(_kTestPath, _kTestBody);
    final Step step = _writeStep(ws);

    final String text = _brief(ws, step, 'implementer');

    expect(text, contains("## The step's tests (frozen; inlined)"));
    expect(text, contains('### `$_kTestPath`\n\n```dart\n$_kTestBody```'));
  });

  test('the test-writer brief does not inline the frozen test file', () {
    final Workspace ws = _workspace()..write(_kTestPath, _kTestBody);
    final Step step = _writeStep(ws);

    expect(
      _brief(ws, step, 'test-writer'),
      isNot(contains("## The step's tests (frozen; inlined)")),
    );
  });

  test('a file the step changes is marked new only when it does not exist', () {
    final Workspace ws = _workspace()
      ..write('packages/demo/lib/old.dart', 'class Old {}\n');
    final Step step = _writeStep(
      ws,
      extra:
          'files:\n  - packages/demo/lib/old.dart\n'
          '  - packages/demo/lib/fresh.dart\n',
    );

    final String text = _brief(ws, step, 'implementer');

    expect(
      text,
      contains(
        '## The files this step changes (`files:`)\n\n'
        '- `packages/demo/lib/old.dart`\n'
        '- `packages/demo/lib/fresh.dart` (new)',
      ),
    );
  });

  test('a read entry is inlined under its own heading, and a missing one is '
      'left out', () {
    final Workspace ws = _workspace()
      ..write('packages/demo/lib/guide.dart', 'const int kGuide = 1;\n');
    final Step step = _writeStep(
      ws,
      extra:
          'read:\n  - packages/demo/lib/guide.dart\n'
          '  - packages/demo/lib/missing.dart\n',
    );

    final String text = _brief(ws, step, 'implementer');

    expect(
      text,
      contains(
        "## What `read:` names (inlined; don't open these again)\n\n"
        '### `packages/demo/lib/guide.dart`\n\n'
        '```markdown\nconst int kGuide = 1;\n```',
      ),
    );
    expect(text, isNot(contains('### `packages/demo/lib/missing.dart`')));
  });

  test('the sections come in the order the agent reads them', () {
    final Workspace ws = _workspace()..write(_kTestPath, _kTestBody);
    final Step step = _writeStep(
      ws,
      extra: 'files:\n  - packages/demo/lib/a.dart\n',
    );

    final String text = _brief(ws, step, 'implementer');

    final int step0 = text.indexOf('## Step file `$_kStepPath`');
    final int files = text.indexOf('## The files this step changes');
    final int tests = text.indexOf("## The step's tests (frozen; inlined)");
    expect(step0, 0);
    expect(files, greaterThan(step0));
    expect(tests, greaterThan(files));
  });
}
