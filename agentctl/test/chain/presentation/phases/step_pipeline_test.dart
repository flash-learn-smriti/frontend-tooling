import 'package:agentctl/src/chain/domain/entities/run_state.dart';
import 'package:agentctl/src/chain/presentation/phases/step_pipeline.dart';
import 'package:agentctl/src/plan/domain/spec.dart';
import 'package:mocktail/mocktail.dart';
import 'package:test/test.dart';

import '../../../_fixture.dart';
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
    runs = <int>[];
    gateFirsts = <bool>[];
  });

  MockPhase phase(int order, {bool applies = true, bool done = false}) {
    final MockPhase m = MockPhase();
    when(() => m.order).thenReturn(order);
    when(() => m.appliesTo(any())).thenReturn(applies);
    when(() => m.isDone(any())).thenReturn(done);
    when(() => m.run(any(), gateFirst: any(named: 'gateFirst')))
        .thenAnswer((Invocation i) async {
          runs.add(order);
          gateFirsts.add(i.namedArguments[#gateFirst]! as bool);
        });
    return m;
  }

  Future<void> run(List<MockPhase> phases, Step s) =>
      StepPipeline(ctx: u.ctx, store: u.store, phases: phases).run(s);

  test('phases given out of order run once each in ascending order, each with gateFirst false (A13)', () async {
    await run(<MockPhase>[phase(30), phase(10), phase(20)], u.step('01-01'));

    expect(runs, <int>[10, 20, 30]);
    expect(gateFirsts, <bool>[false, false, false]);
  });

  test(
    'a phase whose appliesTo is false or whose isDone is true is not run (A13)',
    () async {
      await run(<MockPhase>[
        phase(10, applies: false),
        phase(20, done: true),
        phase(30),
      ], u.step('01-01'));

      expect(runs, <int>[30]);
    },
  );

  test("when the step's last commit is a human one, only the first phase run gets gateFirst true (A13)", () async {
    u
      ..commit('aaaaaaaa1', '01-01', 'red')
      ..commit('bbbbbbbb2', '01-01', 'human');

    await run(<MockPhase>[
      phase(10, applies: false),
      phase(20),
      phase(30),
    ], u.step('01-01'));

    expect(runs, <int>[20, 30]);
    expect(gateFirsts, <bool>[true, false]);
  });

  test("an amend as the step's last commit before its red commit gives red gateFirst (A32)", () async {
    u.commit('aaaaaaaa1', '01-01', 'amend');

    await run(<MockPhase>[phase(10), phase(20)], u.step('01-01'));

    expect(runs, <int>[10, 20]);
    expect(gateFirsts, <bool>[true, false]);
  });

  test("an amend as the step's last commit after green gives check gateFirst (A32)", () async {
    u
      ..commit('aaaaaaaa1', '01-01', 'red')
      ..commit('bbbbbbbb2', '01-01', 'green')
      ..commit('cccccccc3', '01-01', 'amend');

    await run(<MockPhase>[
      phase(10, done: true),
      phase(20, done: true),
      phase(30),
      phase(40),
    ], u.step('01-01'));

    expect(runs, <int>[30, 40]);
    expect(gateFirsts, <bool>[true, false]);
  });

  test('a phase that amends the step in the run state hands the amended step to the next phase (A18)', () async {
    final Step original = u.step('01-01');
    final Step amended = Step.parse(
      original.path,
      stepFile(id: '01-01').replaceFirst('title: Step 01-01', 'title: Amended'),
    );
    final MockPhase first = phase(10);
    when(() => first.run(any(), gateFirst: any(named: 'gateFirst')))
        .thenAnswer((_) async {
          u.store.update(
            (RunState s) => s.copyWith(
              chain: Chain(s.chain!.number, s.chain!.dir, <Step>[
                amended,
                ...s.chain!.steps.where((Step x) => x.id != '01-01'),
              ]),
            ),
          );
        });
    final List<String> seen = <String>[];
    final MockPhase second = MockPhase();
    when(() => second.order).thenReturn(20);
    when(() => second.appliesTo(any())).thenAnswer((Invocation i) {
      seen.add((i.positionalArguments.first as Step).title);
      return true;
    });
    when(() => second.isDone(any())).thenAnswer((Invocation i) {
      seen.add((i.positionalArguments.first as Step).title);
      return false;
    });
    when(() => second.run(any(), gateFirst: any(named: 'gateFirst')))
        .thenAnswer((Invocation i) async {
          seen.add((i.positionalArguments.first as Step).title);
        });

    await run(<MockPhase>[first, second], original);

    expect(seen, <String>['Amended', 'Amended', 'Amended']);
  });

  test(
    'a step missing from the chain keeps the step it was given (A18)',
    () async {
      final Step given = Step.parse(
        u.step('01-01').path,
        stepFile(id: '09-09'),
      );
      final List<String> seen = <String>[];
      final MockPhase m = MockPhase();
      when(() => m.order).thenReturn(10);
      when(() => m.appliesTo(any())).thenAnswer((Invocation i) {
        seen.add((i.positionalArguments.first as Step).id);
        return true;
      });
      when(() => m.isDone(any())).thenReturn(false);
      when(() => m.run(any(), gateFirst: any(named: 'gateFirst')))
          .thenAnswer((Invocation i) async {
            seen.add((i.positionalArguments.first as Step).id);
          });

      await run(<MockPhase>[m], given);

      expect(seen, <String>['09-09', '09-09']);
    },
  );

  test('a step with a done commit in the chain runs no phase (A13)', () async {
    u.commit('aaaaaaaa1', '01-01', 'done');

    await run(<MockPhase>[phase(10), phase(20)], u.step('01-01'));

    expect(runs, isEmpty);
  });
}
