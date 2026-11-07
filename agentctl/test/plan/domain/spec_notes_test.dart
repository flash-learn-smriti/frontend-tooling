import 'package:agentctl/src/plan/domain/entities/linked_note.dart';
import 'package:agentctl/src/plan/domain/spec_notes.dart';
import 'package:agentctl/src/workspace/data/memory_file_store.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:test/test.dart';

import '../../support/plan_builders.dart';
import '../../support/recording_shell.dart';

const _notes = 'docs/specs/topic/notes';

Workspace _ws() => Workspace('/w', RecordingShell(), files: MemoryFileStore());

void main() {
  test("parses tags, topic, kind and id from a note's frontmatter, flow or block (A1)", () {
    final block = LinkedNote.parse(
      '$_notes/d2_rollout.md',
      '---\ntags:\n  - spec-note\ntopic: topic\nkind: decision\nid: D2\n---\n'
          '# D2 · rollout\n\nBODY\n',
    );
    expect(block.specNote, isTrue);
    expect(block.topic, 'topic');
    expect(block.kind, 'decision');
    expect(block.id, 'D2');
    expect(block.name, 'd2_rollout');
    expect(block.path, '$_notes/d2_rollout.md');
    expect(block.body, '# D2 · rollout\n\nBODY');

    final flow = LinkedNote.parse(
      '$_notes/a3_x.md',
      '---\ntags: [spec-note]\n---\n\nbody\n',
    );
    expect(flow.specNote, isTrue);
    expect(flow.topic, isNull);
    expect(flow.kind, isNull);
    expect(flow.id, isNull);
    expect(flow.body, 'body');
  });

  test('leaves every frontmatter value null and keeps the whole file as the body when there is no frontmatter (A1)', () {
    final note = LinkedNote.parse('$_notes/plain.md', '# Plain\n\ntext\n');
    expect(note.topic, isNull);
    expect(note.kind, isNull);
    expect(note.id, isNull);
    expect(note.specNote, isFalse);
    expect(note.body, '# Plain\n\ntext');
  });

  test('leaves every frontmatter value null when it is unparsable or not a map (A1)', () {
    for (final source in [
      '---\ntags: [spec-note\n---\nbody',
      '---\n- a\n---\nbody',
    ]) {
      late LinkedNote note;
      expect(
        () => note = LinkedNote.parse('$_notes/bad.md', source),
        returnsNormally,
      );
      expect(note.topic, isNull);
      expect(note.kind, isNull);
      expect(note.id, isNull);
      expect(note.specNote, isFalse);
    }
  });

  test(
    'loads every .md directly under notes/ in path order and nothing else (A2)',
    () {
      final ws = _ws();
      final plan = planOf([
        [planStep(1, 1, 'tool/agentctl')],
      ]);
      ws.write(
        '$_notes/d2_rollout.md',
        '---\ntags:\n  - spec-note\ntopic: topic\nkind: decision\nid: D2\n---\n'
            '# D2 · rollout\n\nBODY',
      );
      ws.write('$_notes/a3_x.md', '---\ntags: [spec-note]\n---\nx');
      ws.write('$_notes/plain.md', '# plain');
      ws.write('$_notes/shot.png', 'png');
      ws.write('$_notes/sub/inner.md', '# inner');

      final notes = specNotes(ws, plan);

      expect(
        notes.map((n) => n.path),
        orderedEquals([
          '$_notes/a3_x.md',
          '$_notes/d2_rollout.md',
          '$_notes/plain.md',
        ]),
      );
      expect(notes[1].id, 'D2');
      expect(notes[1].kind, 'decision');
      expect(notes[1].body, '# D2 · rollout\n\nBODY');
    },
  );

  test('has no notes for a spec without a notes/ folder (A2)', () {
    final plan = planOf([
      [planStep(1, 1, 'tool/agentctl')],
    ]);
    expect(specNotes(_ws(), plan), isEmpty);
  });

  test('collects requirements.md and plan.md without their frontmatter and each step by its path (A3)', () {
    final ws = _ws();
    final step = planStep(1, 1, 'tool/agentctl');
    final plan = planOf([
      [step],
    ]);
    ws.write(
      'docs/specs/topic/requirements.md',
      '---\ntopic: topic\n---\n# Req',
    );
    ws.write('docs/specs/topic/plan.md', '---\nformat: 3\n---\n# Plan');

    expect(specBodies(ws, plan), {
      'docs/specs/topic/requirements.md': '# Req',
      'docs/specs/topic/plan.md': '# Plan',
      step.path: step.body,
    });
  });

  test(
    'leaves a missing requirements.md or plan.md out of the bodies (A3)',
    () {
      final step = planStep(1, 1, 'tool/agentctl');
      final plan = planOf([
        [step],
      ]);

      final noReq = _ws()..write('docs/specs/topic/plan.md', '# Plan');
      expect(specBodies(noReq, plan), {
        'docs/specs/topic/plan.md': '# Plan',
        step.path: step.body,
      });

      final noPlan = _ws()..write('docs/specs/topic/requirements.md', '# Req');
      expect(specBodies(noPlan, plan), {
        'docs/specs/topic/requirements.md': '# Req',
        step.path: step.body,
      });
    },
  );
}
