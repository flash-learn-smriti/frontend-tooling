import 'dart:io';

import 'package:agentctl/src/agents/domain/entities/agent_entities.dart';
import 'package:agentctl/src/agents/domain/roles.dart';
import 'package:agentctl/src/chain/domain/entities/ledger_row.dart';
import 'package:agentctl/src/chain/domain/entities/usage.dart';
import 'package:agentctl/src/chain/presentation/run/wrap_up.dart';
import 'package:agentctl/src/core/failure.dart';
import 'package:agentctl/src/github/domain/entities/board_config.dart';
import 'package:agentctl/src/github/domain/entities/github_entities.dart';
import 'package:agentctl/src/reporting/domain/run_stats.dart';
import 'package:agentctl/src/workspace/domain/repo.dart';
import 'package:fpdart/fpdart.dart';
import 'package:mocktail/mocktail.dart';
import 'package:test/test.dart';

import '../../../support/chain_run_builders.dart';
import '../../../support/fake_board.dart';
import '../../../support/fake_github.dart';
import '../../../support/mocks.dart';
import '../../../support/run_unit.dart';

const String _kRequirements = '''
---
tags:
  - spec
topic: topic
status: Draft
planned_steps: 25
---
# Requirements

| **Status** | Draft |
| **Last updated** | 2026-01-01 |
| **GitHub issue** | [#7](https://github.com/o/r/issues/7) |

## Progress

<!-- progress:start -->
old
<!-- progress:end -->
''';

const String _kRequirementsPath = '/w/docs/specs/topic/requirements.md';

PullRequest _pr(
  int number, {
  required bool draft,
  String base = 'feat-topic',
}) => PullRequest(
  number,
  'https://pr/$number',
  'OPEN',
  isDraft: draft,
  base: base,
);

void main() {
  late RunUnit u;
  late FakeBoard board;
  late FakeGitHub github;
  late MockGitRepositoryInterface git;
  late WrapUp wrap;

  void build({required bool chainOneDraft}) {
    board = FakeBoard();
    u = RunUnit(plan: twoChainPlan(), chainNumber: 2, board: board);
    github = FakeGitHub();
    git = MockGitRepositoryInterface();
    final MockAgentLauncher agents = MockAgentLauncher();
    final MockCommitter committer = MockCommitter();
    final MockRunRecords records = MockRunRecords();
    final MockGitHubReporter reporter = MockGitHubReporter();
    final MockLessons lessons = MockLessons();
    u.files
      ..write(_kRequirementsPath, _kRequirements)
      ..write(
        '/w/tool/agentctl/templates/cost-report.md',
        File('templates/cost-report.md').readAsStringSync(),
      );
    u.ledger.record(
      const LedgerRow.agent(
        launch: 'l1',
        key: '02-01/red',
        role: 'test-writer',
        rung: 0,
        attempt: 1,
        model: 'm',
        effort: 'e',
        session: 's1',
        subtype: 'success',
        usage: Usage(input: 100, output: 50),
        costUsd: 0.5,
      ),
    );
    github.prs['feat-topic'] = _pr(20, draft: true, base: 'dev');
    github.prs['feat-topic--01'] = _pr(7, draft: chainOneDraft);
    when(lessons.appendLessons).thenAnswer((_) async => '');
    when(records.reviewTallies).thenReturn(<String, ReviewTally>{});
    when(
      () => committer.commitPhase(
        subject: any(named: 'subject'),
        trailers: any(named: 'trailers'),
        scope: any(named: 'scope'),
        body: any(named: 'body'),
      ),
    ).thenAnswer((_) async => 'abcdef01');
    when(() => reporter.syncGitHub(any(), narrative: any(named: 'narrative')))
        .thenAnswer((_) async {});
    when(reporter.refreshFeaturePr).thenAnswer((_) async {});
    when(
      () => agents.runFixed(
        key: any(named: 'key'),
        role: any(named: 'role'),
        brief: any(named: 'brief'),
        inlined: any(named: 'inlined'),
      ),
    ).thenAnswer(
      (_) async => const AgentOutcome(
        sessionId: 's',
        structured: <String, Object?>{'text': 'x'},
      ),
    );
    wrap = buildWrapUp(
      u,
      github: github,
      agents: agents,
      committer: committer,
      records: records,
      reporter: reporter,
      lessons: lessons,
      git: git,
    );
  }

  void startLog(String log) =>
      when(() => git.out(<String>['log', '--all', '--format=%cI%x1f%B%x1e']))
          .thenAnswer((Invocation _) async => Right<Failure, String>(log));

  setUpAll(() {
    registerFallbackValue(CommitScope(allowed: (_) => true));
    registerFallbackValue(role('scribe'));
  });

  test("while another chain's PR is a draft, wrap-up keeps the feature PR and card as they are (A16)", () async {
    build(chainOneDraft: true);
    startLog('');

    await wrap.wrapUp();

    expect(github.prs['feat-topic']!.isDraft, isTrue);
    expect(github.events, isNot(contains('ready 20')));
    expect(board.statuses, isNot(contains(7)));
  });

  test('when every other chain is ready, wrap-up readies the feature PR, moves its card to In review (A16)', () async {
    build(chainOneDraft: false);
    startLog('');

    await wrap.wrapUp();

    expect(github.prs['feat-topic']!.isDraft, isFalse);
    expect(github.events, contains('ready 20'));
    expect(board.statuses[7], BoardStatus.inReview);
  });

  test('last chain, start 60h ago, 25 steps: actual_days 2.5, steps_per_day_actual 10.0, drift comment (A16)', () async {
    build(chainOneDraft: false);
    final DateTime started = u.clock.now().subtract(const Duration(hours: 60));
    startLog(
      '${started.toIso8601String()}\x1fstart\n\n'
      'Agent-Topic: topic\nAgent-Phase: start\x1e',
    );

    await wrap.wrapUp();

    final String doc = u.files.read(_kRequirementsPath).toNullable()!;
    expect(doc, contains('actual_days: 2.5'));
    expect(doc, contains('steps_per_day_actual: 10.0'));
    expect(github.issueComments[7], hasLength(1));
  });

  test('without a start commit no actuals are written and the issue gets no '
      'comment (A16)', () async {
    build(chainOneDraft: false);
    startLog('');

    await wrap.wrapUp();

    final String doc = u.files.read(_kRequirementsPath).toNullable()!;
    expect(doc, isNot(contains('actual_days')));
    expect(doc, isNot(contains('steps_per_day_actual')));
    expect(github.issueComments, isNot(contains(7)));
  });
}
