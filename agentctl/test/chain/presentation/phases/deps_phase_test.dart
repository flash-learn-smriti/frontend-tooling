import 'package:agentctl/src/chain/presentation/phases/deps_phase.dart';
import 'package:agentctl/src/plan/domain/entities/step.dart';
import 'package:agentctl/src/workspace/data/io_host_environment.dart';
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
  late bool pubAddFails;

  setUpAll(() {
    registerFallbackValue(CommitScope(allowed: (_) => true));
  });

  Step demoStep() => Step.parse(
    'docs/specs/topic/chains/01-first/01-01-first.md',
    stepFile2(
      fields: {
        'version': '0.2.0',
        'deps': '{add: ["collection:^1.19.0"], remove: [equatable]}',
      },
    ),
  );

  setUp(() {
    declaring = demoStep();
    u = RunUnit(
      plan: planOf([
        [declaring],
      ]),
    );
    u.files
      ..write(
        '/w/packages/demo/pubspec.yaml',
        'name: demo\nversion: 0.1.0\ndependencies:\n  equatable: ^2.0.0\n',
      )
      ..write('/w/pubspec.lock', '# lock\n');
    events = [];
    pubAddFails = false;
    u.shell.onCall((e, a) => a.first == 'pub', (a) {
      events.add('pub ${a.skip(1).join(' ')}');
      return pubAddFails && a[1] == 'add'
          ? const ProcResult(1, '', 'version solving failed')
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

  DepsPhase phase() => DepsPhase(
    ctx: u.ctx,
    store: u.store,
    ws: u.ws,
    committer: committer,
    dependencies: dependencies,
    infra: InfraRetry(clock: u.clock),
    host: MapHostEnvironment(const {'PATH': '/usr/bin:/bin'}),
  );

  test("a step with deps: and version: runs pub remove then pub add in packages/demo, rewrites version: 0.2.0 and commits 'build(demo): 01-01 deps and version' with phase deps (A13)", () async {
    await phase().run(declaring);

    expect(
      [for (final (exe, args) in u.shell.calls) '$exe ${args.join(' ')}'],
      ['dart pub remove equatable', 'dart pub add collection:^1.19.0'],
    );
    expect(u.shell.cwds, ['/w/packages/demo', '/w/packages/demo']);
    expect(u.ws.read('packages/demo/pubspec.yaml'), contains('version: 0.2.0'));
    final call = verify(
      () => committer.commitPhase(
        subject: captureAny(named: 'subject'),
        trailers: captureAny(named: 'trailers'),
        scope: any(named: 'scope'),
      ),
    )..called(1);
    expect(call.captured[0], 'build(demo): 01-01 deps and version');
    expect(call.captured[1], {
      'Topic': 'topic',
      'Chain': '01',
      'Step': '01-01',
      'Phase': 'deps',
      'Review': '',
      'Finding': '',
    });
  });

  test('dependencies are resolved after pub add and before the commit, whose scope allows only pubspec.lock and packages/demo/pubspec.yaml (A13)', () async {
    await phase().run(declaring);

    expect(events, [
      'pub remove equatable',
      'pub add collection:^1.19.0',
      'resolve',
      'commit',
    ]);
    verify(() => dependencies.resolve('01-01 deps')).called(1);
    final scope =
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

  test('appliesTo is true only for a step that declares deps: or version:, and isDone only once a deps commit of the step is in the chain (A13)', () {
    final versionOnly = planStep(1, 2, 'demo', version: '0.3.0');
    final depsOnly = planStep(1, 3, 'demo', add: ['collection:^1.19.0']);
    final neither = planStep(1, 4, 'demo');

    expect(phase().appliesTo(declaring), isTrue);
    expect(phase().appliesTo(versionOnly), isTrue);
    expect(phase().appliesTo(depsOnly), isTrue);
    expect(phase().appliesTo(neither), isFalse);

    expect(phase().isDone(declaring), isFalse);
    u.commit('aaaaaaaa1', '01-01', 'red');
    u.commit('bbbbbbbb2', '01-02', 'deps');
    u.commit('cccccccc3', '01-01', 'deps', chain: '02');
    expect(phase().isDone(declaring), isFalse);
    u.commit('dddddddd4', '01-01', 'deps');
    expect(phase().isDone(declaring), isTrue);
  });

  test("a failing pub add throws a non-overridable Halt at '01-01 deps' carrying pub's output, with no resolve and no commit (A13)", () async {
    pubAddFails = true;

    await expectLater(
      phase().run(declaring),
      throwsA(
        isA<Halt>()
            .having((h) => h.where, 'where', '01-01 deps')
            .having((h) => h.overridable, 'overridable', isFalse)
            .having((h) => h.step, 'step', '01-01')
            .having(
              (h) => h.details,
              'details',
              contains('version solving failed'),
            ),
      ),
    );

    verifyNever(() => dependencies.resolve(any()));
    verifyNever(
      () => committer.commitPhase(
        subject: any(named: 'subject'),
        trailers: any(named: 'trailers'),
        scope: any(named: 'scope'),
      ),
    );
  });
}
