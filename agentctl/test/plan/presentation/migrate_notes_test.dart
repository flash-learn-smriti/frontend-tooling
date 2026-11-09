import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/github/domain/entities/github_entities.dart';
import 'package:agentctl/src/plan/presentation/migrate_notes.dart';
import 'package:agentctl/src/workspace/data/memory_file_store.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:test/test.dart';

import '../../support/fake_github.dart';
import '../../support/recording_shell.dart';

const _dir = 'docs/specs/topic';
const _notes = '$_dir/notes';
const _stepPath = '$_dir/chains/01-a/01-01-a.md';
const _unmerged =
    'feat-topic is not merged into dev; pass --force to migrate anyway';

Workspace _ws() => Workspace('/w', RecordingShell(), files: MemoryFileStore());

Workspace _spec({String stepBody = '# 01-01\n\nCites A1.\n'}) {
  final ws = _ws();
  ws.write(
    '$_dir/requirements.md',
    '---\ntopic: topic\n---\n# Requirements\n\n## Acceptance examples\n\n'
        '- **A1** — Given a deck, when it opens,\n'
        '  then the cards show. ^a1\n'
        '- **A2** — Then it saves.\n\n'
        '## Decisions\n\nSee the **Decisions** table in plan.md.\n',
  );
  ws.write(
    '$_dir/plan.md',
    '---\ntopic: topic\n---\n# Plan\n\n## Decisions\n\n'
        '| # | Topic | Decision |\n|---|---|---|\n'
        '| D1 | Scope | Only the command. *(planner)* |\n',
  );
  ws.write(
    _stepPath,
    '---\nid: 01-01\npackages: [tool/agentctl]\ndecisions: [D1]\n---\n'
    '$stepBody',
  );
  return ws;
}

FakeGitHub _github(String? state) {
  final fake = FakeGitHub();
  if (state != null) {
    fake.prs['feat-topic'] = PullRequest(
      9,
      'u',
      state,
      base: 'dev',
      head: 'feat-topic',
    );
  }
  return fake;
}

Future<List<String>> _none() async => [];

Future<GateResult> _run(
  Workspace ws,
  FakeGitHub fake, {
  bool force = false,
  Future<List<String>> Function() planIssues = _none,
}) => migrateNotes(ws, 'topic', gh: fake, force: force, planIssues: planIssues);

Matcher _refusal(String message) =>
    throwsA(isA<GateError>().having((e) => e.message, 'message', message));

void main() {
  test('refuses a spec without a merged PR into dev, or when GitHub fails, '
      'and writes nothing (A8)', () async {
    final ws = _spec();
    final before = ws.read('$_dir/requirements.md');

    for (final fake in [_github(null), _github('OPEN'), _github('CLOSED')]) {
      await expectLater(_run(ws, fake), _refusal(_unmerged));
    }

    final failing = _github('MERGED')..failures['findPr'] = 1;
    await expectLater(
      _run(ws, failing),
      throwsA(
        isA<GateError>().having(
          (e) => e.message,
          'message',
          allOf(startsWith('$_unmerged\n'), contains('network down')),
        ),
      ),
    );

    expect(ws.read('$_dir/requirements.md'), before);
    expect(ws.exists('$_notes/a1_given_a_deck.md'), isFalse);
    expect(ws.exists('$_notes/d1_scope.md'), isFalse);
  });

  test('migrates a spec whose PR is merged and lists the changed files '
      'sorted, and a second run reports nothing to migrate with changed '
      'empty (A6, A8, A10)', () async {
    final ws = _spec();
    final fake = _github('MERGED');

    final first = await _run(ws, fake);

    expect(first.gate, 'migrate-notes');
    expect(first.ok, isTrue);
    final changed = (first.data['changed']! as List).cast<String>();
    expect(changed, isNotEmpty);
    expect(changed, [...changed]..sort());
    expect(
      changed,
      containsAll([
        '$_dir/plan.md',
        '$_dir/requirements.md',
        '$_notes/a1_given_a_deck.md',
        '$_notes/d1_scope.md',
      ]),
    );
    expect(first.data['issues'], isEmpty);
    expect(first.summary, '${changed.length} file(s) changed');
    expect(ws.exists('$_notes/d1_scope.md'), isTrue);

    final second = await _run(ws, fake);

    expect(second.ok, isTrue);
    expect(second.data['changed'], isEmpty);
    expect(second.summary, 'nothing to migrate');
  });

  test('never asks GitHub when forced (A8)', () async {
    final ws = _spec();
    final fake = _github(null);

    final result = await _run(ws, fake, force: true);

    expect(fake.calls, isEmpty);
    expect(result.data['changed'], isNotEmpty);
    expect(ws.exists('$_notes/d1_scope.md'), isTrue);
  });

  test('refuses a folder without plan.md or requirements.md before asking '
      'GitHub (A9)', () async {
    final fake = _github('MERGED');

    final noPlan = _ws()..write('$_dir/requirements.md', '# Req');
    await expectLater(
      _run(noPlan, fake),
      _refusal('$_dir is not a spec: no plan.md'),
    );

    final noReq = _ws()..write('$_dir/plan.md', '# Plan');
    await expectLater(
      _run(noReq, fake),
      _refusal('$_dir is not a spec: no requirements.md'),
    );

    expect(fake.calls, isEmpty);
  });

  test(
    'refuses on a conflict naming the file and writes nothing (A7)',
    () async {
      final ws = _spec();
      ws.write('$_notes/d1_scope.md', '# something else\n');
      final before = ws.read('$_dir/plan.md');

      await expectLater(
        _run(ws, _github('MERGED')),
        _refusal('$_notes/d1_scope.md: exists with other content'),
      );

      expect(ws.read('$_dir/plan.md'), before);
      expect(ws.exists('$_notes/a1_given_a_deck.md'), isFalse);
    },
  );

  test('is ok only when the note rules pass, listing them and counting the '
      'other plan-check issues (A10)', () async {
    final ws = _spec(stepBody: '# 01-01\n\nCites A1 and A12.\n');
    const cites =
        '$_stepPath: cites A12, which no behaviour note of this spec declares';

    final result = await _run(
      ws,
      _github('MERGED'),
      planIssues: () async => [cites, 'retired format 1', 'step too big'],
    );

    expect(result.ok, isFalse);
    expect(result.data['issues'], [cites]);
    expect(result.data['other_issues'], 2);
    expect(result.summary, endsWith(', 1 note issue(s)'));
  });
}
