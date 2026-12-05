import 'package:agentctl/src/chain/domain/entities/run_context.dart';
import 'package:agentctl/src/chain/domain/entities/run_state.dart';
import 'package:agentctl/src/chain/presentation/run/run_access.dart';
import 'package:agentctl/src/plan/domain/entities/step.dart';
import 'package:test/test.dart';

import '../../../support/plan_builders.dart';
import '../../../support/run_unit.dart';

class _Access with RunAccess {
  _Access(this.ctx, this.store);

  @override
  final RunContext ctx;
  @override
  final RunStateStore store;
}

void main() {
  RunUnit declaring() => RunUnit(
    plan: planOf(<List<Step>>[
      <Step>[planStep(1, 1, 'demo', version: '0.2.0'), planStep(1, 2, 'demo')],
    ]),
  );

  _Access accessOf(RunUnit u) => _Access(u.ctx, u.store);

  test('nextUnit of a step that declares version: with no deps commit is 01-01/deps (A17)', () {
    expect(accessOf(declaring()).nextUnit(), '01-01/deps');
  });

  test('nextUnit of that step once its deps commit of chain 01 exists is 01-01/red (A17)', () {
    final RunUnit u = declaring()..commit('aaaaaaaa1', '01-01', 'deps');
    expect(accessOf(u).nextUnit(), '01-01/red');
  });

  test('nextUnit of a strict step that declares neither version: nor deps: is 01-01/red (A17)', () {
    final RunUnit u = RunUnit(
      plan: planOf(<List<Step>>[
        <Step>[planStep(1, 1, 'demo', tdd: 'strict')],
      ]),
    );
    expect(accessOf(u).nextUnit(), '01-01/red');
  });

  test("a commit of chain 02 with the same step and phase does not count for chain 01's nextUnit (A17)", () {
    final RunUnit u = declaring()
      ..commit('bbbbbbbb1', '01-01', 'deps', chain: '02');
    expect(accessOf(u).nextUnit(), '01-01/deps');
  });

  test("where is 'preflight' while currentKey is empty, and currentKey otherwise (A17)", () {
    final RunUnit u = declaring();
    final _Access a = accessOf(u);
    expect(a.where, 'preflight');
    u.store.update((RunState s) => s.copyWith(currentKey: '01-01/red'));
    expect(a.where, '01-01/red');
  });
}
