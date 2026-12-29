import 'dart:math';

import 'package:agentctl/src/plan/domain/entities/note_migration.dart';
import 'package:agentctl/src/plan/domain/format4_rules.dart';
import 'package:agentctl/src/plan/domain/note_migration.dart';
import 'package:agentctl/src/plan/domain/spec.dart';
import 'package:agentctl/src/workspace/data/memory_file_store.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:test/test.dart';

import '../../support/recording_shell.dart';

const String _kDir = 'docs/specs/topic';
const String _kNotes = '$_kDir/notes';
const String _kStepPath = '$_kDir/chains/01-a/01-01-a.md';
const String _kA1Name = 'a1_given_a_deck_with_many_cards';
const String _kA1Text =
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
  final Workspace ws = _ws()
    ..write(
      '$_kDir/requirements.md',
      _requirements(
        bullets ??
            '- **A1** — Given a deck, when it opens,\n'
                '  then the cards show. ^a1\n'
                '- **A2** — Then it saves.',
      ),
    )
    ..write(
      '$_kDir/plan.md',
      _plan(
        rows ??
            '| D1 | Scope | Only the command. *(planner)* |\n'
                r'| D2 | Links | Keep [[planning|guide]] and `a\|b`. (user) |',
        front: planFront,
      ),
    )
    ..write(_kStepPath, step ?? _step('# 01-01\n\nCites A1.\n'));
  return ws;
}

NoteMigration _run(Workspace ws) => noteMigration(ws, Plan.load(ws, 'topic'));

void _apply(Workspace ws, Map<String, String> writes) {
  for (final MapEntry<String, String> e in writes.entries) {
    ws.write(e.key, e.value);
  }
}

void main() {
  test('writes behaviour and decision notes and rewrites requirements and plan of an old spec (A1, A3)', () {
    final Workspace ws = _spec();
    final String before = ws.read('$_kDir/requirements.md');

    final NoteMigration migration = _run(ws);

    expect(migration.conflicts, isEmpty);
    expect(migration.writes.keys.toSet(), <String>{
      '$_kNotes/a1_given_a_deck.md',
      '$_kNotes/a2_then_it_saves.md',
      '$_kNotes/d1_scope.md',
      '$_kNotes/d2_links.md',
      '$_kDir/requirements.md',
      '$_kDir/plan.md',
    });
    expect(
      migration.writes['$_kNotes/a1_given_a_deck.md'],
      '---\ntags:\n  - spec-note\ntopic: topic\nkind: behaviour\nid: A1\n---\n'
      '# A1 · Given a deck\n\nGiven a deck, when it opens,\n'
      'then the cards show.\n',
    );
    expect(
      migration.writes['$_kNotes/d1_scope.md'],
      endsWith('# D1 · Scope\n\nOnly the command. *(planner)*\n'),
    );
    expect(
      migration.writes['$_kNotes/d2_links.md'],
      endsWith('\nKeep [[planning|guide]] and `a|b`. (user)\n'),
    );

    final String req = migration.writes['$_kDir/requirements.md']!;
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

    final String plan = migration.writes['$_kDir/plan.md']!;
    expect(plan, contains('format: 4'));
    expect(plan, contains('- [[specs/topic/notes/d1_scope|D1 — Scope]]'));
    expect(plan, contains('- [[specs/topic/notes/d2_links|D2 — Links]]'));
    expect(plan, isNot(contains('| D1 |')));
    expect(plan, isNot(contains('| # | Topic |')));
  });

  test("links a step body's copied line and keeps the step's frontmatter byte for byte (A4)", () {
    const String copied = '  - $_kA1Text';
    final String source = _step('# 01-01\n\nCites A1.\n\n$copied\n');
    final Workspace ws = _spec(bullets: '- **A1** — $_kA1Text', step: source);

    final NoteMigration migration = _run(ws);

    expect(
      migration.writes[_kStepPath],
      source.replaceFirst(
        copied,
        '  - [[specs/topic/notes/$_kA1Name|A1 — Given a deck with many cards]]',
      ),
    );
  });

  test(
    'has no writes for its own applied result, nor for a format-4 spec (A6)',
    () {
      final Workspace ws = _spec();
      final NoteMigration first = _run(ws);
      expect(first.writes, isNotEmpty);
      _apply(ws, first.writes);

      final NoteMigration again = _run(ws);
      expect(again.writes, isEmpty);
      expect(again.conflicts, isEmpty);

      final Workspace v4 = _spec(planFront: 'topic: topic\nformat: 4');
      final NoteMigration untouched = _run(v4);
      expect(untouched.writes, isEmpty);
      expect(untouched.conflicts, isEmpty);
    },
  );

  test('leaves out a target note that already holds the same content (A7)', () {
    final Workspace ws = _spec();
    final NoteMigration first = _run(ws);
    final Map<String, String> noteWrites = <String, String>{
      for (final MapEntry<String, String> e in first.writes.entries)
        if (e.key.startsWith('$_kNotes/')) e.key: e.value,
    };
    expect(noteWrites, hasLength(4));
    _apply(ws, noteWrites);

    final NoteMigration second = _run(ws);

    expect(second.conflicts, isEmpty);
    expect(second.writes.keys.toSet(), <String>{
      '$_kDir/requirements.md',
      '$_kDir/plan.md',
    });
  });

  test('reports a conflict for a note already declaring a migrated id or a target with other content (A7)', () {
    final Workspace declaring = _spec()
      ..write(
        '$_kNotes/other_name.md',
        '---\ntags:\n  - spec-note\ntopic: topic\nkind: behaviour\nid: A1\n---\n'
            '# A1 · Other\n\nbody\n',
      );
    final NoteMigration byId = _run(declaring);
    expect(byId.conflicts, <String>[
      '$_kNotes/other_name.md: already declares A1',
    ]);
    expect(byId.writes, isEmpty);

    final Workspace differing = _spec()
      ..write('$_kNotes/d1_scope.md', '# something else\n');
    final NoteMigration byContent = _run(differing);
    expect(byContent.conflicts, <String>[
      '$_kNotes/d1_scope.md: exists with other content',
    ]);
    expect(byContent.writes, isEmpty);
  });

  test('over 30 seeded random old specs format4Issues of the applied result is empty (A10)', () {
    final Random random = Random(23);
    const List<String> words = <String>[
      'deck',
      'card',
      'opens',
      'saves',
      'shows',
      'review',
    ];
    String sentence(String lead) =>
        '$lead ${List<String>.generate(4 + random.nextInt(4), (_) => words[random.nextInt(words.length)]).join(' ')}';

    for (int i = 0; i < 30; i++) {
      final int bullets = 1 + random.nextInt(5);
      final int rows = 1 + random.nextInt(5);
      final int cited = 1 + random.nextInt(bullets);
      final int decided = 1 + random.nextInt(rows);
      final Workspace ws = _spec(
        bullets: <String>[
          for (int n = 1; n <= bullets; n++)
            if (random.nextBool())
              '- **A$n** — ${sentence('Given')}, then ${sentence('it')}.'
            else
              '- **A$n** — ${sentence('Then')}.\n  ${sentence('and')}. ^a$n',
        ].join('\n'),
        rows: <String>[
          for (int n = 1; n <= rows; n++)
            '| D$n | ${sentence('Topic')} | ${sentence('Decision')}. (user) |',
        ].join('\n'),
        step: _step('# 01-01\n\nCites A$cited.\n', decisions: 'D$decided'),
      );

      final NoteMigration migration = _run(ws);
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

  test('lists differing targets in path order and writes nothing (A7)', () {
    final Workspace ws = _spec()
      ..write('$_kNotes/d2_links.md', '# other\n')
      ..write('$_kNotes/d1_scope.md', '# other\n');
    final NoteMigration migration = _run(ws);
    expect(migration.conflicts, <String>[
      '$_kNotes/d1_scope.md: exists with other content',
      '$_kNotes/d2_links.md: exists with other content',
    ]);
    expect(migration.writes, isEmpty);
  });

  test(
    'lists an id conflict and a content conflict together, sorted by path (A7)',
    () {
      final Workspace ws = _spec()
        ..write(
          '$_kNotes/a_other.md',
          '---\ntags:\n  - spec-note\ntopic: topic\nkind: behaviour\nid: A1\n---\n'
              '# A1 · Other\n\nbody\n',
        )
        ..write('$_kNotes/d1_scope.md', '# something else\n');
      final NoteMigration migration = _run(ws);
      expect(migration.conflicts, <String>[
        '$_kNotes/a_other.md: already declares A1',
        '$_kNotes/d1_scope.md: exists with other content',
      ]);
      expect(migration.writes, isEmpty);
    },
  );

  test('a spec with no examples or decisions writes no notes (A1)', () {
    final Workspace ws = _spec(bullets: '', rows: '');
    final NoteMigration migration = _run(ws);
    expect(migration.conflicts, isEmpty);
    expect(
      migration.writes.keys.where((String k) => k.startsWith(_kNotes)),
      isEmpty,
    );
  });
}
