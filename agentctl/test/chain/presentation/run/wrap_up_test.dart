import 'dart:io';

import 'package:agentctl/src/agents/domain/entities/agent_entities.dart';
import 'package:agentctl/src/agents/domain/roles.dart';
import 'package:agentctl/src/chain/domain/entities/ledger_row.dart';
import 'package:agentctl/src/chain/domain/entities/run_state.dart';
import 'package:agentctl/src/chain/domain/entities/usage.dart';
import 'package:agentctl/src/chain/presentation/run/wrap_up.dart';
import 'package:agentctl/src/github/domain/entities/github_entities.dart';
import 'package:agentctl/src/reporting/domain/run_stats.dart';
import 'package:agentctl/src/workspace/domain/file_store.dart';
import 'package:agentctl/src/workspace/domain/repo.dart';
import 'package:agentctl/src/workspace/domain/retry.dart';
import 'package:mocktail/mocktail.dart';
import 'package:test/test.dart';

import '../../../support/chain_run_builders.dart';
import '../../../support/fake_github.dart';
import '../../../support/mocks.dart';
import '../../../support/run_unit.dart';

const String _kRequirements = '''
---
tags:
  - spec
topic: topic
status: Draft
---
# Requirements

| **Status** | Draft |
| **Last updated** | 2026-01-01 |

## Progress

<!-- progress:start -->
old
<!-- progress:end -->
''';

const String _kRequirementsPath = '/w/docs/specs/topic/requirements.md';
const String _kRuns = '/w/docs/specs/topic/runs';

void main() {
  late RunUnit u;
  late FakeGitHub github;
  late MockAgentLauncher agents;
  late MockCommitter committer;
  late MockRunRecords records;
  late MockGitHubReporter reporter;
  late MockLessons lessons;
  late WrapUp wrap;
  late List<bool> inDisplay;

  WrapUp wrapFor(RunUnit unit) => buildWrapUp(
    unit,
    github: github,
    agents: agents,
    committer: committer,
    records: records,
    reporter: reporter,
    lessons: lessons,
  );

  setUpAll(() {
    registerFallbackValue(CommitScope(allowed: (_) => true));
    registerFallbackValue(role('scribe'));
  });

  setUp(() {
    u = RunUnit(plan: twoChainPlan());
    github = FakeGitHub();
    agents = MockAgentLauncher();
    committer = MockCommitter();
    records = MockRunRecords();
    reporter = MockGitHubReporter();
    lessons = MockLessons();
    inDisplay = <bool>[];
    u.files
      ..write(_kRequirementsPath, _kRequirements)
      ..write(
        '/w/tool/agentctl/templates/cost-report.md',
        File('templates/cost-report.md').readAsStringSync(),
      );
    u.store.update(
      (RunState s) =>
          s.copyWith(pr: const PullRequest(7, 'https://pr/7', 'OPEN')),
    );
    github.prs['feat-topic--01'] = const PullRequest(
      7,
      'https://pr/7',
      'OPEN',
      isDraft: true,
    );
    u.ledger
      ..record(
        const LedgerRow.agent(
          launch: 'l1',
          key: '01-01/red',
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
      )
      ..record(
        const LedgerRow.halt(
          where: '01-01/green',
          reason: 'gate failed',
          step: '01-01',
        ),
      );
    when(() => lessons.appendLessons()).thenAnswer((_) async => '');
    when(() => records.reviewTallies()).thenReturn(<String, ReviewTally>{});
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
    when(() => reporter.refreshFeaturePr()).thenAnswer((_) async {
      inDisplay.add(InfraRetry.inDisplay);
    });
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
        structured: <String, Object?>{'text': '  The chain did things.\n'},
      ),
    );
    wrap = wrapFor(u);
  });

  test('progressFor marks earlier chains Done, this chain Ready for review, later Pending (A16)', () {
    final WrapUp second = wrapFor(
      RunUnit(plan: twoChainPlan(), chainNumber: 2),
    );

    final String first = wrap.progressFor(_kRequirements);
    final String later = second.progressFor(_kRequirements);

    expect(
      first,
      contains('| 01 | First | Ready for review | 2 | 2026-10-01 |'),
    );
    expect(first, contains('| 02 | Second | Pending | 1 | — |'));
    expect(later, contains('| 01 | First | Done | 2 | — |'));
    expect(
      later,
      contains('| 02 | Second | Ready for review | 1 | 2026-10-01 |'),
    );
    expect(first, contains('| **Status** | In progress |'));
    expect(first, contains('| **Last updated** | 2026-10-01 |'));
    expect(first, contains('status: In progress'));
    expect(first, isNot(contains('status: Draft')));
    expect(first, isNot(contains('\nold\n')));
  });

  test('wrapUp without a wrapup commit writes run note and ledger copy, commits phase wrapup (A16)', () async {
    await wrap.wrapUp();

    expect(u.files.exists('$_kRuns/chain-01.md'), isTrue);
    final List<String> notes = u.files
        .list('$_kRuns/chain-01')
        .getOrElse((_) => <FileEntry>[])
        .map((FileEntry e) => e.path)
        .toList();
    expect(notes, hasLength(1));
    expect(u.files.read(notes.single).toNullable(), contains('gate failed'));
    expect(
      u.files.read('$_kRuns/assets/chain-01.jsonl').toNullable(),
      contains('"key":"01-01/red"'),
    );
    expect(
      u.files.read(_kRequirementsPath).toNullable(),
      contains('Ready for review'),
    );
    final VerificationResult call = verify(
      () => committer.commitPhase(
        subject: captureAny(named: 'subject'),
        trailers: captureAny(named: 'trailers'),
        scope: captureAny(named: 'scope'),
        body: any(named: 'body'),
      ),
    )..called(1);
    expect(call.captured[0], 'docs(topic): chain 01 wrap-up');
    expect((call.captured[1] as Map<String, String>)['Phase'], 'wrapup');
    final bool Function(String path) allowed =
        (call.captured[2] as CommitScope).allowed;
    expect(allowed('docs/specs/topic/requirements.md'), isTrue);
    expect(allowed('docs/lessons/general.md'), isTrue);
    expect(allowed('docs/specs/topic/runs/chain-01.md'), isTrue);
    expect(allowed('docs/specs/topic/runs/assets/chain-01.jsonl'), isTrue);
    expect(allowed('tool/agentctl/lib/x.dart'), isFalse);
    expect(allowed('docs/specs/topic/plan.md'), isFalse);
  });

  test('wrapUp with a wrapup commit present commits nothing and only '
      'finishes on GitHub (A16)', () async {
    u.commit('abcdef01', '01-01', 'wrapup');

    await wrap.wrapUp();

    verifyNever(() => lessons.appendLessons());
    verifyNever(
      () => committer.commitPhase(
        subject: any(named: 'subject'),
        trailers: any(named: 'trailers'),
        scope: any(named: 'scope'),
        body: any(named: 'body'),
      ),
    );
    expect(u.files.read(_kRequirementsPath).toNullable(), _kRequirements);
    expect(u.files.exists('$_kRuns/chain-01.md'), isFalse);
    expect(github.events, contains('ready 7'));
    verify(() => reporter.refreshFeaturePr()).called(1);
  });

  test('finishing syncs review state, marks PR ready outside display budget, refreshes feature PR (A16)', () async {
    await wrap.wrapUp();

    verify(
      () => reporter.syncGitHub(
        'ready for review',
        narrative: 'The chain did things.',
      ),
    ).called(1);
    expect(github.events, contains('ready 7'));
    expect(github.prs['feat-topic--01']!.isDraft, isFalse);
    expect(github.displayed, isNot(contains('markReady')));
    expect(inDisplay, <bool>[true]);
  });

  test("finishing appends the chain's topic, number, tokens and cost to the "
      'history file (A16)', () async {
    await wrap.wrapUp();

    expect(
      u.files.read('/state/history.jsonl').toNullable(),
      '{"topic":"topic","chain":"01","tokens":150,"cost_usd":0.5}\n',
    );
  });

  test("narrative asks the scribe with the done commits' subjects and "
      'returns its trimmed text (A16)', () async {
    u
      ..commit('abcdef01', '01-01', 'done', subject: 'feat: first thing')
      ..commit('abcdef02', '01-01', 'green', subject: 'green only');

    final String text = await wrap.narrative();

    expect(text, 'The chain did things.');
    final VerificationResult call = verify(
      () => agents.runFixed(
        key: captureAny(named: 'key'),
        role: captureAny(named: 'role'),
        brief: captureAny(named: 'brief'),
        inlined: any(named: 'inlined'),
      ),
    )..called(1);
    expect(call.captured[0], 'wrapup/narrative');
    expect((call.captured[1] as Role).name, 'scribe');
    final String brief = call.captured[2] as String;
    expect(brief, contains('- feat: first thing'));
    expect(brief, isNot(contains('green only')));
  });
}
