import 'dart:io';

import 'package:agentctl/src/chain/domain/entities/run_state.dart';
import 'package:agentctl/src/chain/domain/halt_memory.dart';
import 'package:agentctl/src/chain/domain/ledger.dart';
import 'package:agentctl/src/chain/domain/status_file.dart';
import 'package:agentctl/src/chain/presentation/run/halt_reporter.dart';
import 'package:agentctl/src/chain/presentation/run/run_support.dart';
import 'package:agentctl/src/core/failure.dart';
import 'package:agentctl/src/github/domain/entities/github_entities.dart';
import 'package:agentctl/src/reporting/domain/run_notes.dart';
import 'package:agentctl/src/reporting/domain/run_stats.dart';
import 'package:agentctl/src/workspace/domain/repo.dart';
import 'package:agentctl/src/workspace/domain/retry.dart';
import 'package:agentctl/src/workspace/domain/shell.dart';
import 'package:agentctl/src/workspace/domain/templates.dart';
import 'package:fpdart/fpdart.dart';
import 'package:mocktail/mocktail.dart';
import 'package:test/test.dart';

import '../../../support/fake_github.dart';
import '../../../support/mocks.dart';
import '../../../support/run_unit.dart';

void main() {
  late RunUnit u;
  late FakeGitHub github;
  late MockRepo repo;
  late MockGitRepositoryInterface git;
  late MockGitHubReporter reporter;
  late MockRunRecords records;
  late HaltReporter halts;

  const String key = '01-01/green';

  void answer(String args, String stdout) =>
      when(
        () => git.run(
          any(
            that: predicate<List<String>>(
              (List<String> a) => a.join(' ') == args,
            ),
          ),
        ),
      ).thenAnswer(
        (Invocation _) async =>
            Right<Failure, ProcResult>(ProcResult(0, stdout, '')),
      );

  Halt halt({bool infra = false}) => Halt(
    '01-01 green',
    'the gate failed',
    details: 'three tests',
    step: '01-01',
    infra: infra,
    exhausted: true,
    overridable: true,
  );

  void withPr() => u.store.update(
    (RunState s) =>
        s.copyWith(pr: const PullRequest(7, 'https://pr/7', 'OPEN')),
  );

  setUp(() {
    u = RunUnit();
    github = FakeGitHub();
    repo = MockRepo();
    git = MockGitRepositoryInterface();
    reporter = MockGitHubReporter();
    records = MockRunRecords();
    for (final String name in <String>[
      'halt-report',
      'halt-report-infra',
      'cost-report',
      'commit',
    ]) {
      u.files.write(
        '/w/tool/agentctl/templates/$name.md',
        File('templates/$name.md').readAsStringSync(),
      );
    }
    u.seed(u.step('01-01'));
    u.store.update((RunState s) => s.copyWith(currentKey: key));
    when(() => repo.templates).thenReturn(Templates(u.ws));
    when(() => repo.gitRepository).thenReturn(git);
    when(() => git.head()).thenAnswer(
      (Invocation _) async => const Right<Failure, String>('abc123'),
    );
    answer('status --porcelain=v1 -z -uall', ' M a.dart\x00');
    answer('diff HEAD --binary', '+one');
    answer('ls-files --others --exclude-standard -z', '');
    when(() => reporter.syncGitHub(any())).thenAnswer((_) async {});
    when(() => records.reviewTallies()).thenReturn(<String, ReviewTally>{});
    halts = HaltReporter(
      ctx: u.ctx,
      store: u.store,
      ws: u.ws,
      paths: u.paths,
      repo: repo,
      ledger: u.ledger,
      github: github,
      status: u.status,
      clock: u.clock,
      support: RunSupport(
        ctx: u.ctx,
        store: u.store,
        ws: u.ws,
        paths: u.paths,
        repo: repo,
        infra: InfraRetry(clock: u.clock),
        status: u.status,
        clock: u.clock,
      ),
      records: records,
      reporter: reporter,
    );
  });

  test('a halt a human must fix deletes current.json and saves the '
      'halt record (A16)', () async {
    const InProgress(
      chain: '01',
      key: key,
      role: 'green',
      rung: 1,
      attempt: 0,
      session: 's',
      model: 'm',
      effort: 'e',
    ).save(u.paths.inProgress, files: u.files);

    await halts.reportHalt(halt());

    expect(u.files.exists(u.paths.inProgress), isFalse);
    final HaltRecord record = HaltRecord.load(
      u.paths.halt('01'),
      files: u.files,
      clock: u.clock,
    )!;
    final HaltState state = await HaltState.read(
      u.ws,
      repo,
      u.store.value.chain!,
      key,
    );
    expect(record.key, key);
    expect(record.where, '01-01 green');
    expect(record.reason, 'the gate failed');
    expect(record.exhausted, isTrue);
    expect(record.overridable, isTrue);
    expect(record.report, contains('the gate failed'));
    expect(record.report, contains('three tests'));
    expect(record.head, 'abc123');
    expect(record.tree, state.tree);
    expect(record.plan, state.plan);
  });

  test(
    'an infra halt keeps current.json and saves no halt record (A16)',
    () async {
      const InProgress(
        chain: '01',
        key: key,
        role: 'green',
        rung: 1,
        attempt: 0,
        session: 's',
        model: 'm',
        effort: 'e',
      ).save(u.paths.inProgress, files: u.files);

      await halts.reportHalt(halt(infra: true));

      expect(u.files.exists(u.paths.inProgress), isTrue);
      expect(u.files.exists(u.paths.halt('01')), isFalse);
    },
  );

  test('reportHalt records a halt ledger row and writes the run note to the '
      'state dir (A16)', () async {
    await halts.reportHalt(halt());

    final List<HaltRow> rows = u.ledger.rows().whereType<HaltRow>().toList();
    expect(rows, hasLength(1));
    expect(rows.single.where, '01-01 green');
    expect(rows.single.reason, 'the gate failed');
    expect(rows.single.step, '01-01');
    expect(rows.single.infra, isFalse);
    final String? note = u.files.read(u.paths.runNote('01')).toNullable();
    expect(note, isNotNull);
    expect(note, contains('the gate failed'));
  });

  test('with a PR, reportHalt comments the report and telemetry and '
      'syncs GitHub as halted (A16)', () async {
    withPr();

    await halts.reportHalt(halt());

    final String comment = github.posted.single;
    expect(comment, contains('the gate failed'));
    expect(comment, contains('three tests'));
    expect(comment, endsWith(haltTelemetry(u.ledger.rows())));
    expect(
      comment.indexOf('the gate failed'),
      lessThan(comment.indexOf('<details>')),
    );
    verify(() => reporter.syncGitHub('halted at 01-01 green')).called(1);
  });

  test(
    'with no PR, reportHalt makes no GitHub call and no sync (A16)',
    () async {
      await halts.reportHalt(halt());

      expect(github.calls, isEmpty);
      verifyNever(() => reporter.syncGitHub(any()));
    },
  );

  test('a failed PR comment is logged, writes needs-sync and leaves the status '
      'halted (A16)', () async {
    withPr();
    github.failures['commentPr'] = 1;

    await halts.reportHalt(halt());

    expect(
      u.log,
      contains(startsWith('  (could not update the halt report: ')),
    );
    expect(u.files.exists(u.paths.needsSync), isTrue);
    expect(
      StatusFile.load(u.paths.status, files: u.files, clock: u.clock)?.state,
      'halted',
    );
  });
}
