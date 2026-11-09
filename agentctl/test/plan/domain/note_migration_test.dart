import 'dart:math';

import 'package:agentctl/src/plan/domain/entities/note_migration.dart';
import 'package:agentctl/src/plan/domain/format4_rules.dart';
import 'package:agentctl/src/plan/domain/note_migration.dart';
import 'package:agentctl/src/plan/domain/spec.dart';
import 'package:agentctl/src/workspace/data/memory_file_store.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:test/test.dart';

import '../../support/recording_shell.dart';

const _dir = 'docs/specs/topic';
const _notes = '$_dir/notes';
const _stepPath = '$_dir/chains/01-a/01-01-a.md';
const _a1Name = 'a1_given_a_deck_with_many_cards';
const _a1Text =
    'Given a deck with many cards, when it opens, then the cards show in order.';

Workspace _ws() => Workspace('/w', RecordingShell(), files: MemoryFileStore());

String _requirements(String bullets) =>
    '---\ntopic: topic\n---\n# Requirements\n\n## Acceptance examples\n\n'
    '$bullets\n\n## Decisions\n\nSee the **Decisions** table in plan.md.\n';

String _plan(String rows, {String front = 'topic: topic'}) =>
    '---\n$front\n---\n# Plan\n\n## Decisions\n\n'
    '| # | Topic | Decision |\n|---|---|---|\n$rows\n';

String _step(String body, {String decisions = 'D1'}) =>
    '---\nid: 01-01\npackages: [tool/agentctl]\ndecisions: [$decisions]\n---\n'
    '$body';

Workspace _spec({
  String? bullets,
  String? rows,
  String? step,
  String planFront = 'topic: topic',
}) {
  final ws = _ws();
  ws.write(
    '$_dir/requirements.md',
    _requirements(
      bullets ??
          '- **A1** — Given a deck, when it opens,\n'
              '  then the cards show. ^a1\n'
              '- **A2** — Then it saves.',
    ),
  );
  ws.write(
    '$_dir/plan.md',
    _plan(
      rows ??
          '| D1 | Scope | Only the command. *(planner)* |\n'
              r'| D2 | Links | Keep [[planning|guide]] and `a\|b`. (user) |',
      front: planFront,
    ),
  );
  ws.write(_stepPath, step ?? _step('# 01-01\n\nCites A1.\n'));
  return ws;
}

NoteMigration _run(Workspace ws) => noteMigration(ws, Plan.load(ws, 'topic'));

void _apply(Workspace ws, Map<String, String> writes) {
  for (final e in writes.entries) {
    ws.write(e.key, e.value);
  }
}

void main() {
  test('writes a behaviour and a decision note and rewrites requirements.md and plan.md of an old spec (A1, A3)', () {
    final ws = _spec();
    final before = ws.read('$_dir/requirements.md');

    final migration = _run(ws);

    expect(migration.conflicts, isEmpty);
    expect(migration.writes.keys.toSet(), {
      '$_notes/a1_given_a_deck.md',
      '$_notes/a2_then_it_saves.md',
      '$_notes/d1_scope.md',
      '$_notes/d2_links.md',
      '$_dir/requirements.md',
      '$_dir/plan.md',
    });
    expect(
      migration.writes['$_notes/a1_given_a_deck.md'],
      '---\ntags:\n  - spec-note\ntopic: topic\nkind: behaviour\nid: A1\n---\n'
      '# A1 · Given a deck\n\nGiven a deck, when it opens,\n'
      'then the cards show.\n',
    );
    expect(
      migration.writes['$_notes/d1_scope.md'],
      endsWith('# D1 · Scope\n\nOnly the command. *(planner)*\n'),
    );
    expect(
      migration.writes['$_notes/d2_links.md'],
      endsWith('\nKeep [[planning|guide]] and `a|b`. (user)\n'),
    );

    final req = migration.writes['$_dir/requirements.md']!;
    expect(req, isNot(equals(before)));
    expect(
      req,
      contains('- [[specs/topic/notes/a1_given_a_deck|A1 — Given a deck]]'),
    );
    expect(
      req,
      contains('- [[specs/topic/notes/a2_then_it_saves|A2 — Then it saves]]'),
    );
    expect(req, isNot(contains('then the cards show.')));

    final plan = migration.writes['$_dir/plan.md']!;
    expect(plan, contains('format: 4'));
    expect(plan, contains('- [[specs/topic/notes/d1_scope|D1 — Scope]]'));
    expect(plan, contains('- [[specs/topic/notes/d2_links|D2 — Links]]'));
    expect(plan, isNot(contains('| D1 |')));
    expect(plan, isNot(contains('| # | Topic |')));
  });

  test("links a step body's copied line and keeps the step's frontmatter byte for byte (A4)", () {
    const copied = '  - $_a1Text';
    final source = _step('# 01-01\n\nCites A1.\n\n$copied\n');
    final ws = _spec(bullets: '- **A1** — $_a1Text', step: source);

    final migration = _run(ws);

    expect(
      migration.writes[_stepPath],
      source.replaceFirst(
        copied,
        '  - [[specs/topic/notes/$_a1Name|A1 — Given a deck with many cards]]',
      ),
    );
  });

  test(
    'has no writes for its own applied result, nor for a format-4 spec (A6)',
    () {
      final ws = _spec();
      final first = _run(ws);
      expect(first.writes, isNotEmpty);
      _apply(ws, first.writes);

      final again = _run(ws);
      expect(again.writes, isEmpty);
      expect(again.conflicts, isEmpty);

      final v4 = _spec(planFront: 'topic: topic\nformat: 4');
      final untouched = _run(v4);
      expect(untouched.writes, isEmpty);
      expect(untouched.conflicts, isEmpty);
    },
  );

  test('leaves out a target note that already holds the same content (A7)', () {
    final ws = _spec();
    final first = _run(ws);
    final noteWrites = <String, String>{
      for (final e in first.writes.entries)
        if (e.key.startsWith('$_notes/')) e.key: e.value,
    };
    expect(noteWrites, hasLength(4));
    _apply(ws, noteWrites);

    final second = _run(ws);

    expect(second.conflicts, isEmpty);
    expect(second.writes.keys.toSet(), {
      '$_dir/requirements.md',
      '$_dir/plan.md',
    });
  });

  test('reports a conflict for an existing note declaring a migrated id and for a target file with other content (A7)', () {
    final declaring = _spec();
    declaring.write(
      '$_notes/other_name.md',
      '---\ntags:\n  - spec-note\ntopic: topic\nkind: behaviour\nid: A1\n---\n'
          '# A1 · Other\n\nbody\n',
    );
    final byId = _run(declaring);
    expect(byId.conflicts, ['$_notes/other_name.md: already declares A1']);
    expect(byId.writes, isEmpty);

    final differing = _spec();
    differing.write('$_notes/d1_scope.md', '# something else\n');
    final byContent = _run(differing);
    expect(byContent.conflicts, [
      '$_notes/d1_scope.md: exists with other content',
    ]);
    expect(byContent.writes, isEmpty);
  });

  test('over 30 seeded random old specs format4Issues of the applied result is empty (A10)', () {
    final random = Random(23);
    const words = ['deck', 'card', 'opens', 'saves', 'shows', 'review'];
    String sentence(String lead) =>
        '$lead ${List.generate(4 + random.nextInt(4), (_) => words[random.nextInt(words.length)]).join(' ')}';

    for (var i = 0; i < 30; i++) {
      final bullets = 1 + random.nextInt(5);
      final rows = 1 + random.nextInt(5);
      final cited = 1 + random.nextInt(bullets);
      final decided = 1 + random.nextInt(rows);
      final ws = _spec(
        bullets: [
          for (var n = 1; n <= bullets; n++)
            random.nextBool()
                ? '- **A$n** — ${sentence('Given')}, then ${sentence('it')}.'
                : '- **A$n** — ${sentence('Then')}.\n  ${sentence('and')}. ^a$n',
        ].join('\n'),
        rows: [
          for (var n = 1; n <= rows; n++)
            '| D$n | ${sentence('Topic')} | ${sentence('Decision')}. (user) |',
        ].join('\n'),
        step: _step('# 01-01\n\nCites A$cited.\n', decisions: 'D$decided'),
      );

      final migration = _run(ws);
      expect(migration.conflicts, isEmpty, reason: 'spec $i');
      expect(migration.writes, isNotEmpty, reason: 'spec $i');
      _apply(ws, migration.writes);

      expect(
        format4Issues(ws, Plan.load(ws, 'topic')),
        isEmpty,
        reason: 'spec $i',
      );
    }
  });
}
