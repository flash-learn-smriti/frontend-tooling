import 'package:agentctl/src/plan/domain/spec.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:test/test.dart';

import '../../support/plan_builders.dart';
import '../../support/step_brief_notes.dart';

const String _kDecisionsTitle = '## Decisions this step cites (notes/)';
const String _kAcceptanceTitle = '## Acceptance examples it cites (notes/)';

const String _kD2Body = 'D2 first paragraph.\n\nD2 second paragraph.';
const String _kD3Body = 'D3 first paragraph.\n\nD3 second paragraph.';
const String _kA3Body = 'A3 given this.\n\nA3 then that.';

Workspace _workspace() => notesWorkspace(
  bodyOf: (String id) => switch (id) {
    'D2' => _kD2Body,
    'D3' => _kD3Body,
    _ => _kA3Body,
  },
);

String? _section(String text, String title) {
  final int start = text.indexOf(title);
  if (start < 0) {
    return null;
  }
  final int from = start + title.length;
  final int end = text.indexOf('\n## ', from);
  return text.substring(from, end < 0 ? text.length : end);
}

String _brief(Workspace ws, Step step, {required int format}) =>
    briefOf(ws, step, format: format).text;

void main() {
  test("the Decisions section holds each named decision note's body and no table at format 4 (A14)", () {
    final Workspace ws = _workspace();
    final Step step = planStep(
      1,
      1,
      'tool/agentctl',
      decisions: <String>['D2', 'D3'],
      cases: <String>['it works (A3)'],
    );
    writeStep(ws, step);

    final String? section = _section(
      _brief(ws, step, format: 4),
      _kDecisionsTitle,
    );

    expect(section, isNotNull);
    expect(section, contains(_kD2Body));
    expect(section, contains(_kD3Body));
    expect(section, isNot(contains('| --- |')));
    expect(section, isNot(contains('| # |')));
    expect(section!.indexOf(_kD2Body), lessThan(section.indexOf(_kD3Body)));
  });

  test(
    'a step naming no decision has no Decisions section at format 4 (A14)',
    () {
      final Workspace ws = _workspace();
      final Step step = planStep(
        1,
        1,
        'tool/agentctl',
        cases: <String>['it works (A3)'],
      );
      writeStep(ws, step);

      final String text = _brief(ws, step, format: 4);

      expect(text, isNot(contains('Decisions this step cites')));
    },
  );

  test('the acceptance section holds the whole body of each cited behaviour note (A15)', () {
    final Workspace ws = _workspace();
    final Step step = planStep(
      1,
      1,
      'tool/agentctl',
      decisions: <String>['D2'],
      cases: <String>['it works (A3)'],
    );
    writeStep(ws, step);

    final String? section = _section(
      _brief(ws, step, format: 4),
      _kAcceptanceTitle,
    );

    expect(section, isNotNull);
    expect(section, contains(_kA3Body));
    expect(section, isNot(contains(_kD2Body)));
  });

  test('a format-3 step still gets the plan.md table rows and the requirements.md bullets (A17)', () {
    final Workspace ws = _workspace()
      ..write(
        'docs/specs/topic/plan.md',
        '# plan\n\n| # | Topic | Decision |\n| --- | --- | --- |\n'
            '| D1 | x | y |\n',
      )
      ..write(
        'docs/specs/topic/requirements.md',
        '# req\n\n- **A3** — given a, then b.\n',
      );
    final Step step = planStep(
      1,
      1,
      'tool/agentctl',
      decisions: <String>['D1'],
      cases: <String>['it works (A3)'],
    );
    writeStep(ws, step);

    final String text = _brief(ws, step, format: 3);

    expect(
      _section(text, '## Decisions this step cites (plan.md)'),
      contains('| D1 | x | y |'),
    );
    expect(
      _section(text, '## Acceptance examples it cites (requirements.md)'),
      contains('- **A3** — given a, then b.'),
    );
    expect(text, isNot(contains('(notes/)')));
    expect(text, isNot(contains(_kA3Body)));
  });
}
