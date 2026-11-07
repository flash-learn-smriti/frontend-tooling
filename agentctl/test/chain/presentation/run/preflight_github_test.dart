import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/github/domain/entities/board_config.dart';
import 'package:agentctl/src/github/domain/entities/github_entities.dart';
import 'package:mocktail/mocktail.dart';
import 'package:test/test.dart';

import '../../../support/fake_board.dart';
import '../../../support/preflight_unit.dart';

void main() {
  late PreflightUnit p;
  late FakeBoard board;

  setUp(() {
    board = FakeBoard();
    p = PreflightUnit(board: board)..happy();
  });

  void chainIssue() {
    p.github.issuesByTitle['[topic] Chain 01'] = const Issue(
      11,
      'https://issue/11',
      'OPEN',
    );
  }

  test("with chain issue 11, preflight links the PR on feat-topic with 'Closes #11' and moves card 11 to In progress, with no card for the PR and no milestone (A16)", () async {
    chainIssue();

    await p.preflight.preflight();

    final pr = p.github.prs['feat-topic--01']!;
    expect(pr.base, 'feat-topic');
    expect(pr.body, contains('Closes #11'));
    expect(board.statuses[11], BoardStatus.inProgress);
    expect(board.statuses, isNot(contains(pr.number)));
    expect(p.github.events.where((e) => e.contains('setMilestone')), isEmpty);
  });

  test('a found chain PR whose base is the default branch is retargeted to the feature branch (A16)', () async {
    p.github.prs['feat-topic--01'] = const PullRequest(
      1,
      'https://pr/feat-topic--01',
      'OPEN',
      base: 'main',
    );

    await p.preflight.preflight();

    expect(p.github.events, contains('retarget 1 feat-topic'));
    expect(p.github.prs['feat-topic--01']?.base, 'feat-topic');
  });

  test("a feature PR into dev makes the stack line 'Targets `feat-topic` · feature PR #20' (A16)", () async {
    p.github.prs['feat-topic'] = const PullRequest(
      20,
      'https://pr/feat-topic',
      'OPEN',
      base: 'dev',
    );

    await p.preflight.preflight();

    expect(p.u.store.value.stackLine, 'Targets `feat-topic` · feature PR #20');
  });

  test('the feature issue 7 named in requirements.md gets its card moved to In progress (A16)', () async {
    await p.preflight.preflight();

    expect(board.statuses[7], BoardStatus.inProgress);
  });

  test('a board whose check fails stops preflight with a GateError before any GitHub call or branch switch (A16)', () async {
    board.options.remove(BoardStatus.draft);

    await expectLater(p.preflight.preflight(), throwsA(isA<GateError>()));

    expect(p.github.calls, isEmpty);
    verifyNever(() => p.git.branch());
    verifyNever(() => p.git.out(any(that: contains('switch'))));
  });
}
