import 'package:agentctl/src/chain/presentation/phases/step_pipeline.dart';
import 'package:agentctl/src/plan/domain/entities/step.dart';
import 'package:mocktail/mocktail.dart';
import 'package:test/test.dart';

import '../../../support/mocks.dart';
import '../../../support/run_unit.dart';

void main() {
  late RunUnit u;
  late List<int> runs;
  late List<bool> gateFirsts;

  setUpAll(() {
    registerFallbackValue(RunUnit().step('01-01'));
  });

  setUp(() {
    u = RunUnit();
    runs = [];
    gateFirsts = [];
  });

  MockPhase phase(int order, {bool applies = true, bool done = false}) {
    final m = MockPhase();
    when(() => m.order).thenReturn(order);
    when(() => m.appliesTo(any())).thenReturn(applies);
    when(() => m.isDone(any())).thenReturn(done);
    when(() => m.run(any(), gateFirst: any(named: 'gateFirst')))
        .thenAnswer((i) async {
          runs.add(order);
          gateFirsts.add(i.namedArguments[#gateFirst]! as bool);
        });
    return m;
  }

  Future<void> run(List<MockPhase> phases, Step s) =>
      StepPipeline(ctx: u.ctx, store: u.store, phases: phases).run(s);

  test('phases given out of order run once each in ascending order, each with gateFirst false (A13)', () async {
    await run([phase(30), phase(10), phase(20)], u.step('01-01'));

    expect(runs, [10, 20, 30]);
    expect(gateFirsts, [false, false, false]);
  });

  test(
    'a phase whose appliesTo is false or whose isDone is true is not run (A13)',
    () async {
      await run([
        phase(10, applies: false),
        phase(20, done: true),
        phase(30),
      ], u.step('01-01'));

      expect(runs, [30]);
    },
  );

  test("when the step's last commit is a human one, only the first phase run gets gateFirst true (A13)", () async {
    u.commit('aaaaaaaa1', '01-01', 'red');
    u.commit('bbbbbbbb2', '01-01', 'human');

    await run([
      phase(10, applies: false),
      phase(20),
      phase(30),
    ], u.step('01-01'));

    expect(runs, [20, 30]);
    expect(gateFirsts, [true, false]);
  });

  test('a step with a done commit in the chain runs no phase (A13)', () async {
    u.commit('aaaaaaaa1', '01-01', 'done');

    await run([phase(10), phase(20)], u.step('01-01'));

    expect(runs, isEmpty);
  });
}
