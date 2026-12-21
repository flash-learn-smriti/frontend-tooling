import 'package:agentctl/src/plan/domain/entities/linked_note.dart';
import 'package:agentctl/src/plan/domain/spec.dart';
import 'package:agentctl/src/plan/domain/spec_notes.dart';
import 'package:agentctl/src/workspace/data/memory_file_store.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:test/test.dart';

import '../../support/plan_builders.dart';
import '../../support/recording_shell.dart';

const String _kNotes = 'docs/specs/topic/notes';

Workspace _ws() => Workspace('/w', RecordingShell(), files: MemoryFileStore());

void main() {
  test("parses tags, topic, kind and id from a note's frontmatter, flow or block (A1)", () {
    final LinkedNote block = LinkedNote.parse(
      '$_kNotes/d2_rollout.md',
      '---\ntags:\n  - spec-note\ntopic: topic\nkind: decision\nid: D2\n---\n'
          '# D2 · rollout\n\nBODY\n',
    );
    expect(block.specNote, isTrue);
    expect(block.topic, 'topic');
    expect(block.kind, 'decision');
    expect(block.id, 'D2');
    expect(block.name, 'd2_rollout');
    expect(block.path, '$_kNotes/d2_rollout.md');
    expect(block.body, '# D2 · rollout\n\nBODY');

    final LinkedNote flow = LinkedNote.parse(
      '$_kNotes/a3_x.md',
      '---\ntags: [spec-note]\n---\n\nbody\n',
    );
    expect(flow.specNote, isTrue);
    expect(flow.topic, isNull);
    expect(flow.kind, isNull);
    expect(flow.id, isNull);
    expect(flow.body, 'body');
  });

  test('leaves frontmatter values null and keeps the whole file as the body without frontmatter (A1)', () {
    final LinkedNote note = LinkedNote.parse(
      '$_kNotes/plain.md',
      '# Plain\n\ntext\n',
    );
    expect(note.topic, isNull);
    expect(note.kind, isNull);
    expect(note.id, isNull);
    expect(note.specNote, isFalse);
    expect(note.body, '# Plain\n\ntext');
  });

  test('leaves every frontmatter value null when it is unparsable or not a map (A1)', () {
    for (final String source in <String>[
      '---\ntags: [spec-note\n---\nbody',
      '---\n- a\n---\nbody',
    ]) {
      late LinkedNote note;
      expect(
        () => note = LinkedNote.parse('$_kNotes/bad.md', source),
        returnsNormally,
      );
      expect(note.topic, isNull);
      expect(note.kind, isNull);
      expect(note.id, isNull);
      expect(note.specNote, isFalse);
    }
  });

  test('loads every .md directly under notes/ in path order and nothing else (A2)', () {
    final Workspace ws = _ws();
    final Plan plan = planOf(<List<Step>>[
      <Step>[planStep(1, 1, 'tool/agentctl')],
    ]);
    ws
      ..write(
        '$_kNotes/d2_rollout.md',
        '---\ntags:\n  - spec-note\ntopic: topic\nkind: decision\nid: D2\n---\n'
            '# D2 · rollout\n\nBODY',
      )
      ..write('$_kNotes/a3_x.md', '---\ntags: [spec-note]\n---\nx')
      ..write('$_kNotes/plain.md', '# plain')
      ..write('$_kNotes/shot.png', 'png')
      ..write('$_kNotes/sub/inner.md', '# inner');

    final List<LinkedNote> notes = specNotes(ws, plan);

    expect(
      notes.map((LinkedNote n) => n.path),
      orderedEquals(<dynamic>[
        '$_kNotes/a3_x.md',
        '$_kNotes/d2_rollout.md',
        '$_kNotes/plain.md',
      ]),
    );
    expect(notes[1].id, 'D2');
    expect(notes[1].kind, 'decision');
    expect(notes[1].body, '# D2 · rollout\n\nBODY');
  });

  test('has no notes for a spec without a notes/ folder (A2)', () {
    final Plan plan = planOf(<List<Step>>[
      <Step>[planStep(1, 1, 'tool/agentctl')],
    ]);
    expect(specNotes(_ws(), plan), isEmpty);
  });

  test('collects requirements.md and plan.md without their frontmatter and each step by its path (A3)', () {
    final Workspace ws = _ws();
    final Step step = planStep(1, 1, 'tool/agentctl');
    final Plan plan = planOf(<List<Step>>[
      <Step>[step],
    ]);
    ws
      ..write(
        'docs/specs/topic/requirements.md',
        '---\ntopic: topic\n---\n# Req',
      )
      ..write('docs/specs/topic/plan.md', '---\nformat: 3\n---\n# Plan');

    expect(specBodies(ws, plan), <String, String>{
      'docs/specs/topic/requirements.md': '# Req',
      'docs/specs/topic/plan.md': '# Plan',
      step.path: step.body,
    });
  });

  test(
    'leaves a missing requirements.md or plan.md out of the bodies (A3)',
    () {
      final Step step = planStep(1, 1, 'tool/agentctl');
      final Plan plan = planOf(<List<Step>>[
        <Step>[step],
      ]);

      final Workspace noReq = _ws()
        ..write('docs/specs/topic/plan.md', '# Plan');
      expect(specBodies(noReq, plan), <String, String>{
        'docs/specs/topic/plan.md': '# Plan',
        step.path: step.body,
      });

      final Workspace noPlan = _ws()
        ..write('docs/specs/topic/requirements.md', '# Req');
      expect(specBodies(noPlan, plan), <String, String>{
        'docs/specs/topic/requirements.md': '# Req',
        step.path: step.body,
      });
    },
  );
}
