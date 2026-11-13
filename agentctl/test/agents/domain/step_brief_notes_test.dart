import 'package:agentctl/src/plan/domain/spec.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:test/test.dart';

import '../../support/plan_builders.dart';
import '../../support/step_brief_notes.dart';

const _decisionsTitle = '## Decisions this step cites (notes/)';
const _acceptanceTitle = '## Acceptance examples it cites (notes/)';

const _d2Body = 'D2 first paragraph.\n\nD2 second paragraph.';
const _d3Body = 'D3 first paragraph.\n\nD3 second paragraph.';
const _a3Body = 'A3 given this.\n\nA3 then that.';

Workspace _workspace() => notesWorkspace(
  bodyOf: (id) => switch (id) {
    'D2' => _d2Body,
    'D3' => _d3Body,
    _ => _a3Body,
  },
);

/// The text under the `##` heading [title], up to the next `##` heading.
String? _section(String text, String title) {
  final start = text.indexOf(title);
  if (start < 0) return null;
  final from = start + title.length;
  final end = text.indexOf('\n## ', from);
  return text.substring(from, end < 0 ? text.length : end);
}

String _brief(Workspace ws, Step step, {required int format}) =>
    briefOf(ws, step, format: format).text;

void main() {
  test('the Decisions section holds each named decision note\'s body and no table at format 4 (A14)', () {
    final ws = _workspace();
    final step = planStep(
      1,
      1,
      'tool/agentctl',
      decisions: ['D2', 'D3'],
      cases: ['it works (A3)'],
    );
    writeStep(ws, step);

    final section = _section(_brief(ws, step, format: 4), _decisionsTitle);

    expect(section, isNotNull);
    expect(section, contains(_d2Body));
    expect(section, contains(_d3Body));
    expect(section, isNot(contains('| --- |')));
    expect(section, isNot(contains('| # |')));
    expect(section!.indexOf(_d2Body), lessThan(section.indexOf(_d3Body)));
  });

  test(
    'a step naming no decision has no Decisions section at format 4 (A14)',
    () {
      final ws = _workspace();
      final step = planStep(1, 1, 'tool/agentctl', cases: ['it works (A3)']);
      writeStep(ws, step);

      final text = _brief(ws, step, format: 4);

      expect(text, isNot(contains('Decisions this step cites')));
    },
  );

  test('the acceptance section holds the whole body of each cited behaviour note (A15)', () {
    final ws = _workspace();
    final step = planStep(
      1,
      1,
      'tool/agentctl',
      decisions: ['D2'],
      cases: ['it works (A3)'],
    );
    writeStep(ws, step);

    final section = _section(_brief(ws, step, format: 4), _acceptanceTitle);

    expect(section, isNotNull);
    expect(section, contains(_a3Body));
    expect(section, isNot(contains(_d2Body)));
  });

  test('a format-3 step still gets the plan.md table rows and the requirements.md bullets (A17)', () {
    final ws = _workspace();
    ws.write(
      'docs/specs/topic/plan.md',
      '# plan\n\n| # | Topic | Decision |\n| --- | --- | --- |\n'
          '| D1 | x | y |\n',
    );
    ws.write(
      'docs/specs/topic/requirements.md',
      '# req\n\n- **A3** — given a, then b.\n',
    );
    final step = planStep(
      1,
      1,
      'tool/agentctl',
      decisions: ['D1'],
      cases: ['it works (A3)'],
    );
    writeStep(ws, step);

    final text = _brief(ws, step, format: 3);

    expect(
      _section(text, '## Decisions this step cites (plan.md)'),
      contains('| D1 | x | y |'),
    );
    expect(
      _section(text, '## Acceptance examples it cites (requirements.md)'),
      contains('- **A3** — given a, then b.'),
    );
    expect(text, isNot(contains('(notes/)')));
    expect(text, isNot(contains(_a3Body)));
  });
}
