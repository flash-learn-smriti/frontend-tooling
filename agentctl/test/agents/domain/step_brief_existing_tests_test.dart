import 'package:agentctl/src/agents/domain/roles.dart';
import 'package:agentctl/src/agents/domain/step_brief.dart';
import 'package:agentctl/src/chain/domain/entities/budgets.dart';
import 'package:agentctl/src/plan/domain/spec.dart';
import 'package:agentctl/src/workspace/data/memory_file_store.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:test/test.dart';

import '../../support/plan_builders.dart';
import '../../support/recording_shell.dart';

const String _kTitle = '## Existing tests this step affects';

const String _kStepPath = 'docs/specs/topic/chains/01-a/01-01-a.md';

const String _kDeleteOldIntent =
    '- Delete `OldIntent` from `packages/demo/lib/intents.dart`.';

const String _kAddPane =
    '- Add `ShellPane` to `panes` in `packages/demo/lib/panes.dart`.';

const String _kNavHarness =
    "import 'package:demo/intents.dart';\n"
    '\n'
    'void main() {\n'
    '  final Object intent = OldIntent();\n'
    '  expect(panes, hasLength(4));\n'
    '}\n';

Workspace _workspace() {
  final Workspace ws =
      Workspace('/w', RecordingShell(), files: MemoryFileStore())
        ..write(
          'pubspec.yaml',
          'name: root\nworkspace:\n  - packages/demo\n  - packages/dependant\n'
              '  - packages/other\n',
        )
        ..write('packages/demo/pubspec.yaml', 'name: demo\n')
        ..write(
          'packages/dependant/pubspec.yaml',
          'name: dependant\ndependencies:\n  demo:\n    path: ../demo\n',
        )
        ..write('packages/other/pubspec.yaml', 'name: other\n')
        ..write('packages/demo/lib/intents.dart', 'class OldIntent {}\n');
  return ws;
}

Step _writeStep(Workspace ws, String body) {
  final String source =
      '---\nid: 01-01\npackages: [demo]\ntdd: strict\n'
      'tests:\n  - file: packages/demo/test/new_behaviour_test.dart\n'
      '    cases:\n      - "it works (A1)"\n---\n'
      '# 01-01\n\n## Do\n\n$body\n';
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
  test('the test-writer brief lists a harness naming a deleted class at file:line (#907)', () {
    final Workspace ws = _workspace()
      ..write('packages/dependant/test/harness/nav_harness.dart', _kNavHarness);
    final Step step = _writeStep(ws, _kDeleteOldIntent);

    final String text = _brief(ws, step);

    expect(text, contains(_kTitle));
    expect(
      _section(text),
      contains('packages/dependant/test/harness/nav_harness.dart:4'),
    );
    expect(_section(text), contains('OldIntent'));
  });

  test('a deleted class referenced in the step package test/ is listed with its line (#907)', () {
    final Workspace ws = _workspace()
      ..write(
        'packages/demo/test/intents_test.dart',
        'void main() {\n  OldIntent();\n}\n',
      );
    final Step step = _writeStep(ws, _kDeleteOldIntent);

    expect(
      _section(_brief(ws, step)),
      contains('packages/demo/test/intents_test.dart:2'),
    );
  });

  test('an integration_test file of the step package is searched for a deleted class (#907)', () {
    final Workspace ws = _workspace()
      ..write(
        'packages/demo/integration_test/flow_test.dart',
        'OldIntent();\n',
      );
    final Step step = _writeStep(ws, _kDeleteOldIntent);

    expect(
      _section(_brief(ws, step)),
      contains('packages/demo/integration_test/flow_test.dart:1'),
    );
  });

  test(
    'a package that does not depend on the step package is not searched (#907)',
    () {
      final Workspace ws = _workspace()
        ..write('packages/other/test/other_test.dart', 'OldIntent();\n')
        ..write('packages/demo/test/intents_test.dart', 'OldIntent();\n');
      final Step step = _writeStep(ws, _kDeleteOldIntent);

      final String section = _section(_brief(ws, step));

      expect(section, contains('packages/demo/test/intents_test.dart:1'));
      expect(section, isNot(contains('packages/other/test/other_test.dart')));
    },
  );

  test('a reference in a dependant lib/ file is not a test hit (#907)', () {
    final Workspace ws = _workspace()
      ..write('packages/dependant/lib/uses.dart', 'OldIntent();\n')
      ..write('packages/dependant/test/harness/nav_harness.dart', _kNavHarness);
    final Step step = _writeStep(ws, _kDeleteOldIntent);

    final String section = _section(_brief(ws, step));

    expect(
      section,
      contains('packages/dependant/test/harness/nav_harness.dart:4'),
    );
    expect(section, isNot(contains('packages/dependant/lib/uses.dart')));
  });

  test('a hit is a whole-word match, so OldIntentLike is not a hit for OldIntent (#907)', () {
    final Workspace ws = _workspace()
      ..write(
        'packages/dependant/test/harness/other_harness.dart',
        'OldIntentLike();\n',
      )
      ..write('packages/demo/test/intents_test.dart', 'OldIntent();\n');
    final Step step = _writeStep(ws, _kDeleteOldIntent);

    final String section = _section(_brief(ws, step));

    expect(section, contains('packages/demo/test/intents_test.dart:1'));
    expect(section, isNot(contains('other_harness.dart')));
  });

  test('a step with no deleted symbol and no hits renders the explicit none line (#907)', () {
    final Workspace ws = _workspace();
    final Step step = _writeStep(ws, _kAddPane);

    final String section = _section(_brief(ws, step));

    expect(section, isNotEmpty);
    expect(RegExp(r'\bnone\b', caseSensitive: false).hasMatch(section), isTrue);
  });

  test(
    'a deleted class with no references renders the explicit none line (#907)',
    () {
      final Workspace ws = _workspace();
      final Step step = _writeStep(ws, _kDeleteOldIntent);

      final String section = _section(_brief(ws, step));

      expect(section, isNotEmpty);
      expect(
        RegExp(r'\bnone\b', caseSensitive: false).hasMatch(section),
        isTrue,
      );
    },
  );

  test('a size pin in a hit file is listed when the Do list grows a collection (#907)', () {
    final Workspace ws = _workspace()
      ..write('packages/dependant/test/harness/nav_harness.dart', _kNavHarness);
    final Step step = _writeStep(ws, '$_kDeleteOldIntent\n$_kAddPane');

    final String section = _section(_brief(ws, step));

    expect(
      section,
      contains('packages/dependant/test/harness/nav_harness.dart:5'),
    );
    expect(section, contains('hasLength(4)'));
  });

  test('a size pin in a hit file is not listed when the Do list grows nothing (#907)', () {
    final Workspace ws = _workspace()
      ..write('packages/dependant/test/harness/nav_harness.dart', _kNavHarness);
    final Step step = _writeStep(ws, _kDeleteOldIntent);

    final String section = _section(_brief(ws, step));

    expect(
      section,
      contains('packages/dependant/test/harness/nav_harness.dart:4'),
    );
    expect(section, isNot(contains('hasLength(4)')));
  });

  test(
    'the section says each listed file is edited or explained in notes (#907)',
    () {
      final Workspace ws = _workspace()
        ..write(
          'packages/dependant/test/harness/nav_harness.dart',
          _kNavHarness,
        );
      final Step step = _writeStep(ws, _kDeleteOldIntent);

      expect(
        RegExp(
          'notes',
          caseSensitive: false,
        ).hasMatch(_section(_brief(ws, step))),
        isTrue,
      );
    },
  );

  test('the implementer brief has no existing-tests section (#907)', () {
    final Workspace ws = _workspace()
      ..write('packages/dependant/test/harness/nav_harness.dart', _kNavHarness);
    final Step step = _writeStep(ws, _kDeleteOldIntent);

    expect(_brief(ws, step), contains(_kTitle));
    expect(_brief(ws, step, roleName: 'implementer'), isNot(contains(_kTitle)));
  });

  test('a dependant harness pin is listed for a grown collection, no deletion (#907)', () {
    final Workspace ws = _workspace()
      ..write('packages/dependant/test/harness/nav_harness.dart', _kNavHarness);
    final Step step = _writeStep(ws, _kAddPane);

    expect(
      _section(_brief(ws, step)),
      contains('packages/dependant/test/harness/nav_harness.dart:5'),
    );
  });

  test('a step package test pin is listed for a grown collection, no deletion (#907)', () {
    final Workspace ws = _workspace()
      ..write(
        'packages/demo/test/panes_test.dart',
        'void main() {\n  expect(panes, hasLength(3));\n}\n',
      );
    final Step step = _writeStep(ws, _kAddPane);

    expect(
      _section(_brief(ws, step)),
      contains('packages/demo/test/panes_test.dart:2'),
    );
  });

  test('a size pin is listed for a grow verb other than Add (#907)', () {
    final Workspace ws = _workspace()
      ..write(
        'packages/demo/test/panes_test.dart',
        'void main() {\n  expect(panes, hasLength(3));\n}\n',
      );
    final Step step = _writeStep(
      ws,
      '- Register `ShellPane` in `panes` in packages/demo/lib/panes.dart.',
    );

    expect(
      _section(_brief(ws, step)),
      contains('packages/demo/test/panes_test.dart:2'),
    );
  });

  test('a second-level dependant harness is listed, matching the red gate scope (#907)', () {
    final Workspace ws = _workspace()
      ..write(
        'pubspec.yaml',
        'name: root\nworkspace:\n  - packages/demo\n  - packages/dependant\n'
            '  - packages/other\n  - packages/top\n',
      )
      ..write(
        'packages/top/pubspec.yaml',
        'name: top\ndependencies:\n  dependant:\n    path: ../dependant\n',
      )
      ..write('packages/top/test/top/top_harness.dart', _kNavHarness);
    final Step step = _writeStep(ws, _kDeleteOldIntent);

    expect(
      _section(_brief(ws, step)),
      contains('packages/top/test/top/top_harness.dart:4'),
    );
  });
}
