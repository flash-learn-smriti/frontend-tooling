import 'dart:io';

import 'package:agentctl/src/agents/domain/entities/agent_entities.dart';
import 'package:agentctl/src/agents/domain/roles.dart';
import 'package:agentctl/src/chain/domain/entities/ledger_row.dart';
import 'package:agentctl/src/chain/domain/entities/usage.dart';
import 'package:agentctl/src/chain/presentation/run/wrap_up.dart';
import 'package:agentctl/src/github/domain/entities/github_entities.dart';
import 'package:agentctl/src/workspace/domain/repo.dart';
import 'package:agentctl/src/workspace/domain/retry.dart';
import 'package:mocktail/mocktail.dart';
import 'package:test/test.dart';

import '../../../support/chain_run_builders.dart';
import '../../../support/fake_github.dart';
import '../../../support/mocks.dart';
import '../../../support/run_unit.dart';

const _requirements = '''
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

const _requirementsPath = '/w/docs/specs/topic/requirements.md';
const _runs = '/w/docs/specs/topic/runs';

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
    inDisplay = [];
    u.files
      ..write(_requirementsPath, _requirements)
      ..write(
        '/w/tool/agentctl/templates/cost-report.md',
        File('templates/cost-report.md').readAsStringSync(),
      );
    u.store.update(
      (s) => s.copyWith(pr: const PullRequest(7, 'https://pr/7', 'OPEN')),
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
    when(() => records.reviewTallies()).thenReturn({});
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
        structured: {'text': '  The chain did things.\n'},
      ),
    );
    wrap = wrapFor(u);
  });

  test('progressFor marks earlier chains Done, this chain Ready for review '
      'dated today and later chains Pending, and sets Status and the '
      'frontmatter status to In progress (A16)', () {
    final second = wrapFor(RunUnit(plan: twoChainPlan(), chainNumber: 2));

    final first = wrap.progressFor(_requirements);
    final later = second.progressFor(_requirements);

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

  test("wrapUp without a wrapup commit writes the chain's run note, one note "
      'per failure and the ledger copy, then commits phase wrapup with a '
      'scope of requirements, lessons and runs only (A16)', () async {
    await wrap.wrapUp();

    expect(u.files.exists('$_runs/chain-01.md'), isTrue);
    final notes = u.files
        .list('$_runs/chain-01')
        .getOrElse((_) => [])
        .map((e) => e.path)
        .toList();
    expect(notes, hasLength(1));
    expect(u.files.read(notes.single).toNullable(), contains('gate failed'));
    expect(
      u.files.read('$_runs/assets/chain-01.jsonl').toNullable(),
      u.files.read(u.ledger.path).toNullable(),
    );
    expect(
      u.files.read(_requirementsPath).toNullable(),
      contains('Ready for review'),
    );
    final call = verify(
      () => committer.commitPhase(
        subject: captureAny(named: 'subject'),
        trailers: captureAny(named: 'trailers'),
        scope: captureAny(named: 'scope'),
        body: any(named: 'body'),
      ),
    )..called(1);
    expect(call.captured[0], 'docs(topic): chain 01 wrap-up');
    expect((call.captured[1] as Map<String, String>)['Phase'], 'wrapup');
    final allowed = (call.captured[2] as CommitScope).allowed;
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
    expect(u.files.read(_requirementsPath).toNullable(), _requirements);
    expect(u.files.exists('$_runs/chain-01.md'), isFalse);
    expect(github.events, contains('ready 7'));
    verify(() => reporter.refreshFeaturePr()).called(1);
  });

  test('finishing syncs ready for review with the narrative, marks the PR '
      'ready outside the display budget and refreshes the feature PR inside '
      'it (A16)', () async {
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
    expect(inDisplay, [true]);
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
    u.commit('abcdef01', '01-01', 'done', subject: 'feat: first thing');
    u.commit('abcdef02', '01-01', 'green', subject: 'green only');

    final text = await wrap.narrative();

    expect(text, 'The chain did things.');
    final call = verify(
      () => agents.runFixed(
        key: captureAny(named: 'key'),
        role: captureAny(named: 'role'),
        brief: captureAny(named: 'brief'),
        inlined: any(named: 'inlined'),
      ),
    )..called(1);
    expect(call.captured[0], 'wrapup/narrative');
    expect((call.captured[1] as Role).name, 'scribe');
    final brief = call.captured[2] as String;
    expect(brief, contains('- feat: first thing'));
    expect(brief, isNot(contains('green only')));
  });
}
