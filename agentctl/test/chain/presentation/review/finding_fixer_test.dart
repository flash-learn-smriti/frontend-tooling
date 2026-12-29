import 'dart:convert';

import 'package:agentctl/src/agents/domain/roles.dart';
import 'package:agentctl/src/chain/domain/entities/finding.dart';
import 'package:agentctl/src/chain/domain/entities/ladder_result.dart';
import 'package:agentctl/src/chain/domain/entities/ledger_row.dart';
import 'package:agentctl/src/chain/domain/entities/review_state.dart';
import 'package:agentctl/src/chain/domain/entities/run_state.dart';
import 'package:agentctl/src/chain/presentation/review/finding_fixer.dart';
import 'package:agentctl/src/chain/presentation/review/review_book.dart';
import 'package:agentctl/src/core/failure.dart';
import 'package:agentctl/src/gates/domain/gates.dart';
import 'package:agentctl/src/github/domain/entities/github_entities.dart';
import 'package:agentctl/src/workspace/domain/repo.dart';
import 'package:fpdart/fpdart.dart';
import 'package:mocktail/mocktail.dart';
import 'package:test/test.dart';

import '../../../support/fake_github.dart';
import '../../../support/mocks.dart';
import '../../../support/run_unit.dart';

typedef _Brief = String Function(int, List<GateOutcome>, String?);

class _Climb {
  _Climb(
    this.key,
    this.role,
    this.phase,
    this.step,
    this.maxRung,
    this.diagnoseLast,
    this.gate,
    this.brief,
  );

  final String key;
  final Role role;
  final String phase;
  final String step;
  final int? maxRung;
  final bool diagnoseLast;
  final List<String> gate;
  final _Brief brief;
}

Finding _finding({
  String file = 'packages/demo/lib/demo.dart',
  String category = 'correctness',
  List<String> removeTests = const <String>[],
}) => Finding(
  id: 'S1',
  data: <String, Object?>{
    'title': 'off by one',
    'file': file,
    'line': 3,
    'category': category,
    'comment': 'c',
    'remove_tests': removeTests,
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
  late FindingFixer fixer;
  late List<_Climb> climbs;
  late List<ReviewState> saves;

  setUpAll(() {
    registerFallbackValue(roles['implementer']);
    registerFallbackValue(const LadderResult(rung: 0));
    registerFallbackValue(CommitScope(allowed: (_) => true));
    registerFallbackValue((int r, List<GateOutcome> f, String? n) => '');
  });

  void stubClimb(LadderResult Function() answer) {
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
    ).thenAnswer((Invocation i) async {
      final Map<Symbol, dynamic> n = i.namedArguments;
      climbs.add(
        _Climb(
          n[#key]! as String,
          n[#role]! as Role,
          n[#phase]! as String,
          n[#step]! as String,
          n[#maxRung] as int?,
          n[#diagnoseLast]! as bool,
          n[#gate]! as List<String>,
          n[#brief]! as _Brief,
        ),
      );
      return answer();
    });
  }

  void stubCommit() {
    when(
      () => committer.commitPhase(
        subject: any(named: 'subject'),
        trailers: any(named: 'trailers'),
        scope: any(named: 'scope'),
        body: any(named: 'body'),
      ),
    ).thenAnswer((_) async => 'sha');
  }

  setUp(() {
    u = RunUnit();
    u.files.write('/w/packages/demo/pubspec.yaml', 'name: demo\n');
    git = MockGitRepositoryInterface();
    ladder = MockLadder();
    committer = MockCommitter();
    reporter = MockGitHubReporter();
    lessons = MockLessons();
    github = FakeGitHub();
    climbs = <_Climb>[];
    saves = <ReviewState>[];
    when(() => git.head())
        .thenAnswer((_) async => const Right<Failure, String>('h'));
    when(() => lessons.forRole(any())).thenReturn('');
    stubCommit();
    stubClimb(() => const LadderResult(rung: 1));
    fixer = FindingFixer(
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
  });

  Future<void> fix(Finding f) => fixer.fixFinding(
    'spec',
    f,
    ReviewBook(ReviewState(findings: <Finding>[f])),
    saves.add,
  );

  test('a correctness finding in lib climbs the fixer at max rung with a new-test gate (A15)', () async {
    await fix(_finding());

    expect(climbs, hasLength(1));
    final _Climb c = climbs.single;
    expect(c.key, 'review/spec/S1-fix');
    expect(c.role, same(roles['fixer']));
    expect(c.phase, 'fix');
    expect(c.step, 'review/spec/S1');
    expect(c.maxRung, u.ctx.budgets.reviewMaxRung);
    expect(c.diagnoseLast, isFalse);
    expect(c.gate, <String>[
      'quick',
      'topic',
      '--since=h',
      '--require-new-test=packages/demo',
    ]);
    expect(
      c.brief(1, const <GateOutcome>[], null),
      contains('fails without your fix'),
    );
  });

  test('lib convention and test spec findings get no --require-new-test or new-test paragraph (A15)', () async {
    await fix(_finding(file: 'lib/a.dart', category: 'convention'));
    await fix(_finding(file: 'test/a_test.dart', category: 'spec'));

    expect(climbs, hasLength(2));
    for (final _Climb c in climbs) {
      expect(c.gate, <String>['quick', 'topic', '--since=h']);
      expect(
        c.brief(1, const <GateOutcome>[], null),
        isNot(contains('fails without')),
      );
    }
  });

  test('remove_tests are written to the allow-removed file and passed as --allow-removed (A15)', () async {
    await fix(_finding(removeTests: <String>['a test', 'b test']));

    final String allow = u.paths.allowRemoved('01', 'S1');
    expect(jsonDecode(u.files.read(allow).getOrElse((_) => '')), <String>[
      'a test',
      'b test',
    ]);
    final _Climb c = climbs.single;
    expect(c.gate, contains('--allow-removed=$allow'));
    final String brief = c.brief(1, const <GateOutcome>[], null);
    expect(brief, contains('`a test`'));
    expect(brief, contains('`b test`'));
  });

  test('without remove_tests no allow file is written and the gate has no '
      '--allow-removed (A15)', () async {
    await fix(_finding());

    expect(u.files.exists(u.paths.allowRemoved('01', 'S1')), isFalse);
    expect(
      climbs.single.gate.where((String a) => a.startsWith('--allow-removed')),
      isEmpty,
    );
  });

  test("a passing climb commits 'fix(topic): review finding S1' with the title body and trailers (A15)", () async {
    await fix(_finding());

    final VerificationResult v = verify(
      () => committer.commitPhase(
        subject: captureAny(named: 'subject'),
        trailers: captureAny(named: 'trailers'),
        scope: any(named: 'scope'),
        body: captureAny(named: 'body'),
      ),
    )..called(1);
    expect(v.captured[0], 'fix(topic): review finding S1');
    expect(v.captured[1], <String, String>{
      'Topic': 'topic',
      'Chain': '01',
      'Step': '',
      'Phase': 'review-fix',
      'Review': 'spec',
      'Finding': 'S1',
      'Rung': '1',
    });
    expect(v.captured[2], 'off by one');
  });

  test('a non-deferrable Halt or StateError from the climb or commit propagates and leaves nothing (A15)', () async {
    void expectUntouched() {
      verifyNever(() => git.out(any()));
      verifyNever(() => reporter.ensureLabel(any()));
      expect(saves, isEmpty);
      expect(u.files.exists(u.paths.ledger('01')), isFalse);
      expect(github.events, isEmpty);
    }

    final Halt halt = Halt('fixer', 'stop');
    stubClimb(() => throw halt);
    await expectLater(fix(_finding()), throwsA(same(halt)));
    expectUntouched();
    verifyNever(
      () => committer.commitPhase(
        subject: any(named: 'subject'),
        trailers: any(named: 'trailers'),
        scope: any(named: 'scope'),
        body: any(named: 'body'),
      ),
    );

    stubClimb(() => throw StateError('boom'));
    await expectLater(fix(_finding()), throwsA(isA<StateError>()));
    expectUntouched();

    stubClimb(() => const LadderResult(rung: 1));
    final Halt commitHalt = Halt('commit', 'protected');
    when(
      () => committer.commitPhase(
        subject: any(named: 'subject'),
        trailers: any(named: 'trailers'),
        scope: any(named: 'scope'),
        body: any(named: 'body'),
      ),
    ).thenThrow(commitHalt);
    await expectLater(fix(_finding()), throwsA(same(commitHalt)));
    expectUntouched();
  });

  Finding second() => const Finding(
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

  test(
    'a batch climbs the fixer once with every finding in the brief',
    () async {
      final List<Finding> batch = <Finding>[_finding(), second()];

      await fixer.fixBatch(
        'spec',
        batch,
        ReviewBook(ReviewState(findings: batch)),
        saves.add,
      );

      expect(climbs, hasLength(1));
      final String brief = climbs.single.brief(1, const <GateOutcome>[], null);
      expect(brief, contains('S1'));
      expect(brief, contains('S2'));
      expect(brief, contains('off by one'));
      expect(brief, contains('second copy'));
    },
  );

  test(
    'a batch commits once with every finding id in the Finding trailer',
    () async {
      final List<Finding> batch = <Finding>[_finding(), second()];

      await fixer.fixBatch(
        'spec',
        batch,
        ReviewBook(ReviewState(findings: batch)),
        saves.add,
      );

      final VerificationResult v = verify(
        () => committer.commitPhase(
          subject: any(named: 'subject'),
          trailers: captureAny(named: 'trailers'),
          scope: any(named: 'scope'),
          body: captureAny(named: 'body'),
        ),
      )..called(1);
      final Map<String, String> trailers = v.captured[0] as Map<String, String>;
      expect(trailers['Phase'], 'review-fix');
      expect(trailers['Finding'], 'S1, S2');
      expect(
        v.captured[1],
        allOf(contains('off by one'), contains('second copy')),
      );
    },
  );

  test('a one-finding batch commits like fixFinding', () async {
    final Finding only = _finding();

    await fixer.fixBatch(
      'spec',
      <Finding>[only],
      ReviewBook(ReviewState(findings: <Finding>[only])),
      saves.add,
    );

    final VerificationResult v = verify(
      () => committer.commitPhase(
        subject: captureAny(named: 'subject'),
        trailers: captureAny(named: 'trailers'),
        scope: any(named: 'scope'),
        body: any(named: 'body'),
      ),
    )..called(1);
    expect(v.captured[0], 'fix(topic): review finding S1');
    expect((v.captured[1] as Map<String, String>)['Finding'], 'S1');
  });

  test('a two-finding batch names both ids in the subject and the brief, '
      'with each finding under its own heading (A15)', () async {
    final List<Finding> batch = <Finding>[_finding(), second()];

    await fixer.fixBatch(
      'spec',
      batch,
      ReviewBook(ReviewState(findings: batch)),
      saves.add,
    );

    final String brief = climbs.single.brief(1, const <GateOutcome>[], null);
    expect(brief, contains('review findings S1, S2 of chain'));
    expect(brief, contains('Fix exactly these findings, together'));
    expect(brief, contains('### S1: off by one'));
    expect(brief, contains('### S2: second copy'));

    final VerificationResult v = verify(
      () => committer.commitPhase(
        subject: captureAny(named: 'subject'),
        trailers: any(named: 'trailers'),
        scope: any(named: 'scope'),
        body: captureAny(named: 'body'),
      ),
    )..called(1);
    expect(v.captured[0], 'fix(topic): review findings S1, S2');
    expect(v.captured[1], 'S1: off by one\nS2: second copy');
  });

  test(
    'a single-finding brief fixes this finding and gives it no heading (A15)',
    () async {
      await fix(_finding());

      final String brief = climbs.single.brief(1, const <GateOutcome>[], null);
      expect(brief, contains('review finding S1 of chain'));
      expect(brief, contains('Fix exactly this finding, in the'));
      expect(brief, contains('"title": "off by one"'));
      expect(brief, isNot(contains('### S1')));
    },
  );

  test('a deferrable batch Halt discards the attempt, commits one defer chore '
      'for both ids, and defers, labels and replies to each (A15)', () async {
    u.store.update(
      (RunState s) =>
          s.copyWith(pr: const PullRequest(7, 'https://pr/7', 'OPEN')),
    );
    when(() => git.out(any()))
        .thenAnswer((_) async => const Right<Failure, String>(''));
    when(() => git.out(any(that: contains('ls-tree'))))
        .thenAnswer((_) async => const Right<Failure, String>('packages\n'));
    when(() => reporter.ensureLabel(any())).thenAnswer((_) async {});
    stubClimb(() => throw Halt('fixer', 'still failing', deferrable: true));
    final List<Finding> batch = <Finding>[_finding(), second()];
    final ReviewBook book = ReviewBook(ReviewState(findings: batch));

    await fixer.fixBatch('spec', batch, book, saves.add);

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

    final VerificationResult v = verify(
      () => committer.commitPhase(
        subject: captureAny(named: 'subject'),
        trailers: captureAny(named: 'trailers'),
        scope: any(named: 'scope'),
        body: captureAny(named: 'body'),
      ),
    )..called(1);
    expect(v.captured[0], 'chore(topic): defer review findings S1, S2');
    expect(v.captured[1], <String, String>{
      'Topic': 'topic',
      'Chain': '01',
      'Step': '',
      'Phase': 'review-defer',
      'Review': 'spec',
      'Finding': 'S1, S2',
    });
    expect(v.captured[2], 'S1: off by one\nS2: second copy\n\nstill failing');

    final List<DeferredRow> rows = u.ledger
        .rows()
        .whereType<DeferredRow>()
        .toList();
    expect(rows.map((DeferredRow r) => r.id), <String>['S1', 'S2']);
    expect(rows.map((DeferredRow r) => r.reason), <String>[
      'still failing',
      'still failing',
    ]);
    expect(book.state.findings.map((Finding f) => f.deferred), <bool>[
      true,
      true,
    ]);
    expect(book.state.findings.map((Finding f) => f.deferReason), <String>[
      'still failing',
      'still failing',
    ]);
    expect(book.state.findings.map((Finding f) => f.replied), <bool>[
      true,
      true,
    ]);
    verify(() => reporter.ensureLabel('agent:deferred')).called(2);
    expect(github.replies.map(((String, String) r) => r.$1), <String>[
      'S1',
      'S2',
    ]);
  });
}
