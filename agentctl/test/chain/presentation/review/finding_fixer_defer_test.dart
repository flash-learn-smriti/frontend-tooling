import 'package:agentctl/src/agents/domain/roles.dart';
import 'package:agentctl/src/chain/domain/entities/finding.dart';
import 'package:agentctl/src/chain/domain/entities/ladder_result.dart';
import 'package:agentctl/src/chain/domain/entities/ledger_row.dart';
import 'package:agentctl/src/chain/domain/entities/review_state.dart';
import 'package:agentctl/src/chain/domain/entities/run_state.dart';
import 'package:agentctl/src/chain/presentation/review/finding_fixer.dart';
import 'package:agentctl/src/chain/presentation/review/review_book.dart';
import 'package:agentctl/src/core/failure.dart';
import 'package:agentctl/src/core/infra_failure.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/gates/domain/gates.dart';
import 'package:agentctl/src/github/domain/entities/github_entities.dart';
import 'package:agentctl/src/workspace/domain/host_profile.dart';
import 'package:agentctl/src/workspace/domain/repo.dart';
import 'package:fpdart/fpdart.dart';
import 'package:mocktail/mocktail.dart';
import 'package:test/test.dart';

import '../../../support/fake_github.dart';
import '../../../support/host_profiles.dart';
import '../../../support/mocks.dart';
import '../../../support/run_unit.dart';

const String _kReason = 'the gate still fails after the last rung (rung 2)';

class _InfraGitHub extends FakeGitHub {
  @override
  Future<Either<Failure, Unit>> replyToFinding(
    int number,
    String id,
    String body,
  ) => throw InfraFailure('gh', 'down');
}

Finding _finding() => const Finding(
  id: 'S1',
  data: <String, Object?>{
    'title': 'off by one',
    'file': 'packages/demo/lib/demo.dart',
    'line': 3,
    'category': 'correctness',
    'comment': 'c',
  },
  challenged: true,
);

void main() {
  late RunUnit u;
  late MockGitRepositoryInterface git;
  late MockLadder ladder;
  late MockCommitter committer;
  late MockGitHubReporter reporter;
  late MockLessons lessons;
  late FakeGitHub github;
  late List<ReviewState> saves;
  late ReviewBook book;

  setUpAll(() {
    registerFallbackValue(roles['implementer']);
    registerFallbackValue(const LadderResult(rung: 0));
    registerFallbackValue(CommitScope(allowed: (_) => true));
    registerFallbackValue((int r, List<GateOutcome> f, String? n) => '');
  });

  FindingFixer build() => FindingFixer(
    ctx: u.ctx,
    store: u.store,
    ws: u.ws,
    paths: u.paths,
    ledger: u.ledger,
    git: git,
    github: github,
    ladder: ladder,
    committer: committer,
    reporter: reporter,
    lessons: lessons,
  );

  setUp(() {
    u = RunUnit();
    u.files.write('/w/packages/demo/pubspec.yaml', 'name: demo\n');
    git = MockGitRepositoryInterface();
    ladder = MockLadder();
    committer = MockCommitter();
    reporter = MockGitHubReporter();
    lessons = MockLessons();
    github = FakeGitHub();
    saves = <ReviewState>[];
    book = ReviewBook(ReviewState(findings: <Finding>[_finding()]));
    when(() => git.head())
        .thenAnswer((_) async => const Right<Failure, String>('h'));
    when(() => git.out(any()))
        .thenAnswer((_) async => const Right<Failure, String>(''));
    when(() => git.out(any(that: contains('ls-tree'))))
        .thenAnswer((_) async => const Right<Failure, String>('packages\n'));
    when(() => lessons.forRole(any())).thenReturn('');
    when(() => reporter.ensureLabel(any())).thenAnswer((_) async {});
    when(
      () => committer.commitPhase(
        subject: any(named: 'subject'),
        trailers: any(named: 'trailers'),
        scope: any(named: 'scope'),
        body: any(named: 'body'),
      ),
    ).thenAnswer((_) async => 'sha');
    when(
      () => ladder.climb(
        key: any(named: 'key'),
        role: any(named: 'role'),
        gate: any(named: 'gate'),
        phase: any(named: 'phase'),
        step: any(named: 'step'),
        brief: any(named: 'brief'),
        prior: any(named: 'prior'),
        gateFirst: any(named: 'gateFirst'),
        startRung: any(named: 'startRung'),
        maxRung: any(named: 'maxRung'),
        diagnoseLast: any(named: 'diagnoseLast'),
        inlined: any(named: 'inlined'),
      ),
    ).thenThrow(Halt('fixer', _kReason, deferrable: true));
  });

  Future<void> defer({bool withPr = true}) {
    if (withPr) {
      u.store.update(
        (RunState s) =>
            s.copyWith(pr: const PullRequest(7, 'https://pr/7', 'OPEN')),
      );
    }
    return build().fixFinding('spec', _finding(), book, saves.add);
  }

  test('a deferrable Halt discards the attempt via ls-tree, restore from HEAD, '
      'then clean (A15)', () async {
    await defer();

    verifyInOrder(<Future<Either<Failure, String>> Function()>[
      () => git.out(<String>[
        'ls-tree',
        '--name-only',
        'HEAD',
        '--',
        'packages',
        'apps',
        'pubspec.lock',
      ]),
      () => git.out(<String>[
        'restore',
        '--staged',
        '--worktree',
        '--source=HEAD',
        '--',
        'packages',
      ]),
      () => git.out(<String>['clean', '-fd', '--', 'packages', 'apps']),
    ]);
  });

  test('a discarded attempt also resets agentctl under self hosting', () async {
    useProfile(const HostProfile(agentctlDir: 'agentctl'));
    u = RunUnit(selfHosting: true);
    u.files.write('/w/agentctl/pubspec.yaml', 'name: agentctl\n');

    await defer();

    verify(
      () => git.out(<String>[
        'ls-tree',
        '--name-only',
        'HEAD',
        '--',
        'packages',
        'apps',
        'agentctl',
        'pubspec.lock',
      ]),
    ).called(1);
    verify(
      () => git.out(<String>[
        'clean',
        '-fd',
        '--',
        'packages',
        'apps',
        'agentctl',
      ]),
    ).called(1);
  });

  test("a deferral commits 'chore(topic): defer review finding S1' and a "
      'deferred row (A15)', () async {
    await defer();

    final VerificationResult v = verify(
      () => committer.commitPhase(
        subject: captureAny(named: 'subject'),
        trailers: captureAny(named: 'trailers'),
        scope: any(named: 'scope'),
        body: captureAny(named: 'body'),
      ),
    )..called(1);
    expect(v.captured[0], 'chore(topic): defer review finding S1');
    expect(v.captured[1], <String, String>{
      'Topic': 'topic',
      'Chain': '01',
      'Step': '',
      'Phase': 'review-defer',
      'Review': 'spec',
      'Finding': 'S1',
    });
    expect(v.captured[2], 'off by one\n\n$_kReason');
    final List<LedgerRow> rows = u.ledger.rows();
    expect(rows, hasLength(1));
    final DeferredRow row = rows.single as DeferredRow;
    expect(row.stage, 'spec');
    expect(row.id, 'S1');
    expect(row.reason, _kReason);
  });

  test('a deferral saves the finding deferred, labels it, and replies '
      "'Not fixed by the agent' (A15)", () async {
    await defer();

    verify(() => reporter.ensureLabel('agent:deferred')).called(1);
    expect(github.replies, hasLength(1));
    final (String id, String body) = github.replies.single;
    expect(id, 'S1');
    expect(body, contains('**Not fixed by the agent**'));
    expect(body, contains(_kReason));
    expect(body, contains('S1: off by one (`packages/demo/lib/demo.dart:3`)'));
    expect(saves, hasLength(2));
    final Finding first = saves.first.findings.single;
    expect(first.deferred, isTrue);
    expect(first.deferReason, _kReason);
    expect(first.replied, isFalse);
    final Finding last = saves.last.findings.single;
    expect(last.deferred, isTrue);
    expect(last.deferReason, _kReason);
    expect(last.replied, isTrue);
  });

  test('replyDeferred logs a GateError from the reply and leaves the finding '
      'unreplied and unsaved (A15)', () async {
    github.failures['replyToFinding'] = 1;
    github.failure = GateError('comment gone');
    await defer();

    expect(github.replies, isEmpty);
    expect(u.log, contains('  (could not reply on finding S1: comment gone)'));
    expect(book.state.findings.single.replied, isFalse);
    expect(saves, hasLength(1));
    expect(saves.single.findings.single.replied, isFalse);
  });

  test('replyDeferred rethrows an InfraFailure from the reply (A15)', () async {
    github = _InfraGitHub();

    await expectLater(defer(), throwsA(isA<InfraFailure>()));
    expect(book.state.findings.single.replied, isFalse);
    expect(saves, hasLength(1));
  });

  test('replyDeferred without a PR sends nothing (A15)', () async {
    await defer(withPr: false);

    expect(github.calls, isNot(contains('replyToFinding')));
    expect(github.replies, isEmpty);
    expect(book.state.findings.single.replied, isFalse);
    expect(saves, hasLength(1));
  });

  test(
    'a deferred batch marks every finding deferred and commits once',
    () async {
      const Finding other = Finding(
        id: 'S2',
        data: <String, Object?>{
          'title': 'second copy',
          'file': 'packages/demo/lib/other.dart',
          'line': 9,
          'category': 'convention',
          'comment': 'c',
        },
        challenged: true,
      );
      book = ReviewBook(ReviewState(findings: <Finding>[_finding(), other]));

      await build().fixBatch(
        'spec',
        <Finding>[_finding(), other],
        book,
        saves.add,
      );

      final VerificationResult v = verify(
        () => committer.commitPhase(
          subject: any(named: 'subject'),
          trailers: captureAny(named: 'trailers'),
          scope: any(named: 'scope'),
          body: any(named: 'body'),
        ),
      )..called(1);
      final Map<String, String> trailers = v.captured[0] as Map<String, String>;
      expect(trailers['Phase'], 'review-defer');
      expect(trailers['Finding'], 'S1, S2');
      expect(
        <bool>[for (final Finding x in book.state.findings) x.deferred],
        <bool>[true, true],
      );
      expect(
        <String>[
          for (final LedgerRow r in u.ledger.rows()) (r as DeferredRow).id,
        ],
        <String>['S1', 'S2'],
      );
    },
  );
}
