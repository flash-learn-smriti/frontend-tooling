import 'package:agentctl/src/plan/domain/spec.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:test/test.dart';

import '../../support/plan_builders.dart';
import '../../support/step_brief_notes.dart';

const _linkedTitle = '## Linked notes (docs/specs/topic/notes/)';

/// [step] with [links] appended to its file as `[[specs/topic/notes/<name>]]`.
Step _linking(Workspace ws, Step step, List<String> links) {
  writeStep(ws, step);
  ws.write(
    step.path,
    '${ws.read(step.path)}\n'
    '${[for (final l in links) '[[specs/topic/notes/$l]]'].join(' ')}\n',
  );
  return step;
}

String _linkedSection(String text) {
  final from = text.indexOf(_linkedTitle);
  expect(from, isNonNegative);
  final start = from + _linkedTitle.length;
  final end = text.indexOf('\n## ', start);
  return text.substring(start, end < 0 ? text.length : end);
}

List<String> _headings(String section) => [
  for (final m in RegExp(r'^### (\S+)$', multiLine: true).allMatches(section))
    m.group(1)!,
];

void main() {
  test('the Linked notes section drops a note the Decisions section rendered (A16)', () {
    final ws = notesWorkspace(withA5: true);
    final step = _linking(
      ws,
      planStep(1, 1, 'tool/agentctl', decisions: ['D2'], cases: ['it (A9)']),
      ['d2_rollout', 'd3_x'],
    );

    final brief = briefOf(ws, step, format: 4);

    expect(_headings(_linkedSection(brief.text)), orderedEquals(['d3_x']));
    expect(RegExp('D2 body text').allMatches(brief.text), hasLength(1));
  });

  test('the Linked notes section drops a note the acceptance section rendered, keeping the others in order (A16)', () {
    final ws = notesWorkspace(withA5: true);
    final step = _linking(
      ws,
      planStep(1, 1, 'tool/agentctl', cases: ['it (A3)']),
      ['d3_x', 'a3_x', 'a5_z', 'd2_rollout'],
    );

    final brief = briefOf(ws, step, format: 4);

    expect(
      _headings(_linkedSection(brief.text)),
      orderedEquals(['d3_x', 'a5_z', 'd2_rollout']),
    );
    expect(RegExp('A3 body text').allMatches(brief.text), hasLength(1));
  });

  test(
    'an inlined note\'s path appears once however many sections hold it (A16)',
    () {
      final ws = notesWorkspace(withA5: true);
      final step = _linking(
        ws,
        planStep(1, 1, 'tool/agentctl', decisions: ['D2'], cases: ['it (A3)']),
        ['d2_rollout', 'd3_x'],
      );

      final inlined = briefOf(ws, step, format: 4).inlined;

      expect(
        inlined,
        unorderedEquals([
          ws.abs(step.path),
          ws.abs('docs/specs/topic/notes/d2_rollout.md'),
          ws.abs('docs/specs/topic/notes/d3_x.md'),
          ws.abs('docs/specs/topic/notes/a3_x.md'),
        ]),
      );
    },
  );

  test('a format-3 step\'s Linked notes section and inlined list are unchanged (A17)', () {
    final ws = notesWorkspace(withA5: true);
    final step = _linking(
      ws,
      planStep(1, 1, 'tool/agentctl', decisions: ['D2'], cases: ['it (A3)']),
      ['d2_rollout', 'a3_x'],
    );

    final brief = briefOf(ws, step, format: 3);

    expect(
      _headings(_linkedSection(brief.text)),
      orderedEquals(['d2_rollout', 'a3_x']),
    );
    expect(
      brief.inlined,
      orderedEquals([
        ws.abs(step.path),
        ws.abs('docs/specs/topic/notes/d2_rollout.md'),
        ws.abs('docs/specs/topic/notes/a3_x.md'),
      ]),
    );
  });
}
