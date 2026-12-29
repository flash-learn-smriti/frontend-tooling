import 'package:agentctl/src/chain/presentation/phases/deps_phase.dart';
import 'package:agentctl/src/core/infra_failure.dart';
import 'package:agentctl/src/plan/domain/entities/step.dart';
import 'package:agentctl/src/workspace/data/io/io_host_environment.dart';
import 'package:agentctl/src/workspace/domain/repo.dart' show CommitScope, Halt;
import 'package:agentctl/src/workspace/domain/retry.dart';
import 'package:agentctl/src/workspace/domain/shell.dart';
import 'package:mocktail/mocktail.dart';
import 'package:test/test.dart';

import '../../../_fixture.dart';
import '../../../support/mocks.dart';
import '../../../support/plan_builders.dart';
import '../../../support/run_unit.dart';

void main() {
  late RunUnit u;
  late MockCommitter committer;
  late MockDependencies dependencies;
  late Step declaring;
  late List<String> events;
  late String? pubAddError;

  setUpAll(() {
    registerFallbackValue(CommitScope(allowed: (_) => true));
  });

  Step demoStep() => Step.parse(
    'docs/specs/topic/chains/01-first/01-01-first.md',
    stepFile2(
      fields: <String, String>{
        'version': '0.2.0',
        'deps': '{add: ["collection:^1.19.0"], remove: [equatable]}',
      },
    ),
  );

  setUp(() {
    declaring = demoStep();
    u = RunUnit(
      plan: planOf(<List<Step>>[
        <Step>[declaring],
      ]),
    );
    u.files
      ..write(
        '/w/packages/demo/pubspec.yaml',
        'name: demo\nversion: 0.1.0\ndependencies:\n  equatable: ^2.0.0\n',
      )
      ..write('/w/pubspec.lock', '# lock\n');
    events = <String>[];
    pubAddError = null;
    u.shell.onCall((String e, List<String> a) => a.first == 'pub', (
      List<String> a,
    ) {
      events.add('pub ${a.skip(1).join(' ')}');
      return pubAddError != null && a[1] == 'add'
          ? ProcResult(1, '', pubAddError!)
          : const ProcResult(0, '', '');
    });
    committer = MockCommitter();
    dependencies = MockDependencies();
    when(() => dependencies.resolve(any())).thenAnswer((_) async {
      events.add('resolve');
    });
    when(
      () => committer.commitPhase(
        subject: any(named: 'subject'),
        trailers: any(named: 'trailers'),
        scope: any(named: 'scope'),
      ),
    ).thenAnswer((_) async {
      events.add('commit');
      return 'abcdef123456';
    });
  });

  DepsPhase phase({InfraRetry? retry}) => DepsPhase(
    ctx: u.ctx,
    store: u.store,
    ws: u.ws,
    committer: committer,
    dependencies: dependencies,
    infra: retry ?? InfraRetry(clock: u.clock),
    host: const MapHostEnvironment(<String, String>{'PATH': '/usr/bin:/bin'}),
  );

  test('a step with deps: and version: runs pub remove and pub add, bumps version, commits deps (A13)', () async {
    await phase().run(declaring);

    expect(
      <String>[
        for (final (String exe, List<dynamic> args) in u.shell.calls)
          '$exe ${args.join(' ')}',
      ],
      <String>['dart pub remove equatable', 'dart pub add collection:^1.19.0'],
    );
    expect(u.shell.cwds, <String>['/w/packages/demo', '/w/packages/demo']);
    expect(u.ws.read('packages/demo/pubspec.yaml'), contains('version: 0.2.0'));
    final VerificationResult call = verify(
      () => committer.commitPhase(
        subject: captureAny(named: 'subject'),
        trailers: captureAny(named: 'trailers'),
        scope: any(named: 'scope'),
      ),
    )..called(1);
    expect(call.captured[0], 'build(demo): 01-01 deps and version');
    expect(call.captured[1], <String, String>{
      'Topic': 'topic',
      'Chain': '01',
      'Step': '01-01',
      'Phase': 'deps',
      'Review': '',
      'Finding': '',
    });
  });

  test('dependencies resolve after pub add and before the commit, scoped to lock and pubspec (A13)', () async {
    await phase().run(declaring);

    expect(events, <String>[
      'pub remove equatable',
      'pub add collection:^1.19.0',
      'resolve',
      'commit',
    ]);
    verify(() => dependencies.resolve('01-01 deps')).called(1);
    final CommitScope scope =
        verify(
              () => committer.commitPhase(
                subject: any(named: 'subject'),
                trailers: any(named: 'trailers'),
                scope: captureAny(named: 'scope'),
              ),
            ).captured.single
            as CommitScope;
    expect(scope.allowed('pubspec.lock'), isTrue);
    expect(scope.allowed('packages/demo/pubspec.yaml'), isTrue);
    expect(scope.allowed('packages/demo/lib/demo.dart'), isFalse);
    expect(scope.allowed('packages/other/pubspec.yaml'), isFalse);
  });

  test('appliesTo only for steps declaring deps: or version:, isDone once a deps commit lands (A13)', () {
    final Step versionOnly = planStep(1, 2, 'demo', version: '0.3.0');
    final Step depsOnly = planStep(
      1,
      3,
      'demo',
      add: <String>['collection:^1.19.0'],
    );
    final Step neither = planStep(1, 4, 'demo');

    expect(phase().appliesTo(declaring), isTrue);
    expect(phase().appliesTo(versionOnly), isTrue);
    expect(phase().appliesTo(depsOnly), isTrue);
    expect(phase().appliesTo(neither), isFalse);

    expect(phase().isDone(declaring), isFalse);
    u
      ..commit('aaaaaaaa1', '01-01', 'red')
      ..commit('bbbbbbbb2', '01-02', 'deps')
      ..commit('cccccccc3', '01-01', 'deps', chain: '02');
    expect(phase().isDone(declaring), isFalse);
    u.commit('dddddddd4', '01-01', 'deps');
    expect(phase().isDone(declaring), isTrue);
  });

  void verifyNoResolveNorCommit() {
    verifyNever(() => dependencies.resolve(any()));
    verifyNever(
      () => committer.commitPhase(
        subject: any(named: 'subject'),
        trailers: any(named: 'trailers'),
        scope: any(named: 'scope'),
      ),
    );
  }

  test("a version-solving failure halts at '01-01 deps' as a plan defect, no resolve or commit (A6)", () async {
    pubAddError = 'version solving failed';

    await expectLater(
      phase().run(declaring),
      throwsA(
        isA<Halt>()
            .having((Halt h) => h.where, 'where', '01-01 deps')
            .having(
              (Halt h) => h.reason,
              'reason',
              "plan defect: the step's deps: do not resolve with the workspace",
            )
            .having((Halt h) => h.overridable, 'overridable', isFalse)
            .having((Halt h) => h.infra, 'infra', isFalse)
            .having((Halt h) => h.step, 'step', '01-01')
            .having(
              (Halt h) => h.details,
              'details',
              contains('version solving failed'),
            ),
      ),
    );

    expect(events.where((String e) => e.startsWith('pub add')), hasLength(1));
    verifyNoResolveNorCommit();
  });

  test(
    'any other failing pub add keeps the could-not-be-applied halt (A6)',
    () async {
      pubAddError = 'Could not find package nope at https://pub.dev';

      await expectLater(
        phase().run(declaring),
        throwsA(
          isA<Halt>()
              .having((Halt h) => h.where, 'where', '01-01 deps')
              .having(
                (Halt h) => h.reason,
                'reason',
                "the step's deps: or version: could not be applied",
              )
              .having((Halt h) => h.overridable, 'overridable', isFalse)
              .having((Halt h) => h.step, 'step', '01-01')
              .having(
                (Halt h) => h.details,
                'details',
                contains('Could not find package nope at https://pub.dev'),
              ),
        ),
      );

      verifyNoResolveNorCommit();
    },
  );

  test('an exhausted pub outage propagates as an InfraFailure, not a deps halt (A6)', () async {
    pubAddError = 'Could not resolve host: pub.dev';

    await expectLater(
      phase(
        retry: InfraRetry(clock: u.clock, budget: Duration.zero),
      ).run(declaring),
      throwsA(isA<InfraFailure>()),
    );

    verifyNoResolveNorCommit();
  });

  test(
    'an upgrade-only step runs pub add, resolves and commits its deps (A6)',
    () async {
      final Step upgrading = Step.parse(
        'docs/specs/topic/chains/01-first/01-01-first.md',
        stepFile2(
          fields: <String, String>{'deps': '{upgrade: ["equatable:^2.1.0"]}'},
        ),
      );

      expect(phase().appliesTo(upgrading), isTrue);
      await phase().run(upgrading);

      expect(events, <String>['pub add equatable:^2.1.0', 'resolve', 'commit']);
    },
  );
}
