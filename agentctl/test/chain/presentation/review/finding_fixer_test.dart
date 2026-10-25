import 'dart:convert';

import 'package:agentctl/src/chain/domain/entities/finding.dart';
import 'package:agentctl/src/chain/domain/entities/ladder_result.dart';
import 'package:agentctl/src/chain/domain/entities/review_state.dart';
import 'package:agentctl/src/chain/presentation/review/finding_fixer.dart';
import 'package:agentctl/src/chain/presentation/review/review_book.dart';
import 'package:agentctl/src/orchestrator/gate_runner.dart';
import 'package:agentctl/src/orchestrator/repo.dart';
import 'package:agentctl/src/orchestrator/roles.dart';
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
  List<String> removeTests = const [],
}) => Finding(
  id: 'S1',
  data: {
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
    registerFallbackValue(roles['implementer']!);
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
    ).thenAnswer((i) async {
      final n = i.namedArguments;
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
    climbs = [];
    saves = [];
    when(() => git.head()).thenAnswer((_) async => const Right('h'));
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
    ReviewBook(ReviewState(findings: [f])),
    saves.add,
  );

  test('a correctness finding in packages/demo/lib climbs one fixer on '
      'review/spec/S1-fix with the review max rung, no last diagnosis and a '
      'quick gate requiring a new test in packages/demo, and the brief asks '
      'for a test that fails without the fix (A15)', () async {
    await fix(_finding());

    expect(climbs, hasLength(1));
    final c = climbs.single;
    expect(c.key, 'review/spec/S1-fix');
    expect(c.role, same(roles['fixer']));
    expect(c.phase, 'fix');
    expect(c.step, 'review/spec/S1');
    expect(c.maxRung, u.ctx.budgets.reviewMaxRung);
    expect(c.diagnoseLast, isFalse);
    expect(c.gate, [
      'quick',
      'topic',
      '--since=h',
      '--require-new-test=packages/demo',
    ]);
    expect(c.brief(1, const [], null), contains('fails without your fix'));
  });

  test('a convention finding in lib/ and a spec finding in test/ get no '
      '--require-new-test and no new-test paragraph (A15)', () async {
    await fix(_finding(file: 'lib/a.dart', category: 'convention'));
    await fix(_finding(file: 'test/a_test.dart', category: 'spec'));

    expect(climbs, hasLength(2));
    for (final c in climbs) {
      expect(c.gate, ['quick', 'topic', '--since=h']);
      expect(c.brief(1, const [], null), isNot(contains('fails without')));
    }
  });

  test("remove_tests are written as JSON to the finding's allow-removed file, "
      'which the gate gets as --allow-removed and the brief names test by '
      'test (A15)', () async {
    await fix(_finding(removeTests: ['a test', 'b test']));

    final allow = u.paths.allowRemoved('01', 'S1');
    expect(jsonDecode(u.files.read(allow).getOrElse((_) => '')), [
      'a test',
      'b test',
    ]);
    final c = climbs.single;
    expect(c.gate, contains('--allow-removed=$allow'));
    final brief = c.brief(1, const [], null);
    expect(brief, contains('`a test`'));
    expect(brief, contains('`b test`'));
  });

  test('without remove_tests no allow file is written and the gate has no '
      '--allow-removed (A15)', () async {
    await fix(_finding());

    expect(u.files.exists(u.paths.allowRemoved('01', 'S1')), isFalse);
    expect(
      climbs.single.gate.where((a) => a.startsWith('--allow-removed')),
      isEmpty,
    );
  });

  test("a passing climb commits 'fix(topic): review finding S1' with the "
      'title as body and phase review-fix, review, finding and rung trailers '
      '(A15)', () async {
    await fix(_finding());

    final v = verify(
      () => committer.commitPhase(
        subject: captureAny(named: 'subject'),
        trailers: captureAny(named: 'trailers'),
        scope: any(named: 'scope'),
        body: captureAny(named: 'body'),
      ),
    )..called(1);
    expect(v.captured[0], 'fix(topic): review finding S1');
    expect(v.captured[1], {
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

  test('a non-deferrable Halt or a StateError from the climb, or a Halt from '
      'the commit, propagates with no restore, no ledger row and no reply '
      '(A15)', () async {
    void expectUntouched() {
      verifyNever(() => git.out(any()));
      verifyNever(() => reporter.ensureLabel(any()));
      expect(saves, isEmpty);
      expect(u.files.exists(u.paths.ledger('01')), isFalse);
      expect(github.events, isEmpty);
    }

    final halt = Halt('fixer', 'stop', deferrable: false);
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
    final commitHalt = Halt('commit', 'protected', deferrable: false);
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
}
