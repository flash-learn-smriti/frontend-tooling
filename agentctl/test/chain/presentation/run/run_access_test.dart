import 'package:agentctl/src/chain/domain/entities/run_context.dart';
import 'package:agentctl/src/chain/domain/entities/run_state.dart';
import 'package:agentctl/src/chain/domain/ledger.dart';
import 'package:agentctl/src/chain/presentation/run/run_access.dart';
import 'package:agentctl/src/plan/domain/entities/step.dart';
import 'package:agentctl/src/workspace/domain/host_profile.dart';
import 'package:agentctl/src/workspace/domain/platforms.dart';
import 'package:agentctl/src/workspace/domain/trailers.dart';
import 'package:test/test.dart';

import '../../../support/host_profiles.dart';
import '../../../support/plan_builders.dart';
import '../../../support/run_unit.dart';

class _Access with RunAccess {
  _Access(this.ctx, this.store, this.ledger);

  @override
  final RunContext ctx;
  @override
  final RunStateStore store;
  final Ledger ledger;
}

void main() {
  RunUnit declaring() => RunUnit(
    plan: planOf(<List<Step>>[
      <Step>[planStep(1, 1, 'demo', version: '0.2.0'), planStep(1, 2, 'demo')],
    ]),
  );

  _Access accessOf(RunUnit u) => _Access(u.ctx, u.store, u.ledger);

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

  RunUnit strictGreen() {
    final RunUnit u = RunUnit(
      plan: planOf(<List<Step>>[
        <Step>[planStep(1, 1, 'demo', tdd: 'strict'), planStep(1, 2, 'demo')],
      ]),
    );
    return u
      ..commit('aaaaaaaa1', '01-01', 'red')
      ..commit('aaaaaaaa2', '01-01', 'green');
  }

  test('nextUnit after green with no mutation row is 01-01/mutation', () {
    expect(accessOf(strictGreen()).nextUnit(), '01-01/mutation');
  });

  test('nextUnit moves past 01-01/mutation once its ledger row exists', () {
    final RunUnit u = strictGreen()
      ..ledger.record(
        const LedgerRow.mutation(
          key: '01-01/mutation',
          hunksTried: 3,
          survivors: 0,
          seconds: 1,
        ),
      );
    expect(accessOf(u).nextUnit(), '01-01/polish');
  });

  test('nextUnit before green is still 01-01/green, not mutation', () {
    final RunUnit u = RunUnit(
      plan: planOf(<List<Step>>[
        <Step>[planStep(1, 1, 'demo', tdd: 'strict')],
      ]),
    )..commit('aaaaaaaa1', '01-01', 'red');
    expect(accessOf(u).nextUnit(), '01-01/green');
  });

  test('has matches every finding id of a batched review-fix commit', () {
    final RunUnit u = declaring()
      ..commit(
        'cccccccc1',
        '',
        'review-fix',
        review: 'clone',
        finding: 'C-1, C-2',
      );
    final _Access a = accessOf(u);

    expect(a.has('review-fix', review: 'clone', finding: 'C-1'), isTrue);
    expect(a.has('review-fix', review: 'clone', finding: 'C-2'), isTrue);
    expect(a.has('review-fix', review: 'clone', finding: 'C-3'), isFalse);
  });

  RunUnit allDone() => RunUnit(
    plan: planOf(<List<Step>>[
      <Step>[planStep(1, 1, 'demo', tdd: 'strict')],
    ]),
  )..commit('dddddddd1', '01-01', 'done');

  test(
    'a done step is skipped, so the next unit is the next step red (A17)',
    () {
      final RunUnit u = RunUnit(
        plan: planOf(<List<Step>>[
          <Step>[
            planStep(1, 1, 'demo', tdd: 'strict'),
            planStep(1, 2, 'demo', tdd: 'strict'),
          ],
        ]),
      )..commit('dddddddd1', '01-01', 'done');
      expect(accessOf(u).nextUnit(), '01-02/red');
    },
  );

  test("with every step done and no chain-gate commit the next unit is 'chain-gate' (A17)", () {
    expect(accessOf(allDone()).nextUnit(), 'chain-gate');
  });

  test("after the chain-gate commit the next unit is 'review/spec' (A17)", () {
    final RunUnit u = allDone()..commit('eeeeeeee1', '', 'chain-gate');
    expect(accessOf(u).nextUnit(), 'review/spec');
  });

  test("after the spec review the next unit is 'review/quality' (A17)", () {
    final RunUnit u = allDone()
      ..commit('eeeeeeee1', '', 'chain-gate')
      ..commit('eeeeeeee2', '', 'review', review: 'spec');
    expect(accessOf(u).nextUnit(), 'review/quality');
  });

  test("after both reviews the next unit is 'wrapup', and after wrapup 'finished' (A17)", () {
    final RunUnit u = allDone()
      ..commit('eeeeeeee1', '', 'chain-gate')
      ..commit('eeeeeeee2', '', 'review', review: 'spec')
      ..commit('eeeeeeee3', '', 'review', review: 'quality');
    expect(accessOf(u).nextUnit(), 'wrapup');
    u.commit('eeeeeeee4', '', 'wrapup');
    expect(accessOf(u).nextUnit(), 'finished');
  });

  test("a characterize step skips green, so after its red the next unit is '01-01/polish' (A17)", () {
    final RunUnit u = RunUnit(
      plan: planOf(<List<Step>>[
        <Step>[planStep(1, 1, 'demo', tdd: 'characterize')],
      ]),
    )..commit('ffffffff1', '01-01', 'red');
    expect(accessOf(u).nextUnit(), '01-01/polish');
  });

  test("a polished characterize step's next unit is '01-01/check' (A17)", () {
    final RunUnit u =
        RunUnit(
            plan: planOf(<List<Step>>[
              <Step>[planStep(1, 1, 'demo', tdd: 'characterize')],
            ]),
          )
          ..commit('ffffffff1', '01-01', 'red')
          ..commit('ffffffff2', '01-01', 'polish');
    expect(accessOf(u).nextUnit(), '01-01/check');
  });

  Step goldenStep(String tdd) => Step.parse(
    'docs/specs/topic/chains/01-a/01-01-a.md',
    '---\nid: 01-01\npackages: [demo]\ntdd: $tdd\n'
        'goldens: [test/goldens/a_golden_test.dart]\n---\n# 01-01\n',
  );

  test("a step with goldens and no snap commit goes to '01-01/snap' after its red (A17)", () {
    final RunUnit u = RunUnit(
      plan: planOf(<List<Step>>[
        <Step>[goldenStep('characterize')],
      ]),
    )..commit('gggggggg1', '01-01', 'red');
    expect(accessOf(u).nextUnit(), '01-01/snap');
  });

  test("a snapped step with goldens moves on to '01-01/polish' (A17)", () {
    final RunUnit u =
        RunUnit(
            plan: planOf(<List<Step>>[
              <Step>[goldenStep('characterize')],
            ]),
          )
          ..commit('gggggggg1', '01-01', 'red')
          ..commit('gggggggg2', '01-01', 'snap');
    expect(accessOf(u).nextUnit(), '01-01/polish');
  });

  test(
    'a strict step with goldens runs its mutation before its snap (A17)',
    () {
      final RunUnit u =
          RunUnit(
              plan: planOf(<List<Step>>[
                <Step>[goldenStep('strict')],
              ]),
            )
            ..commit('gggggggg1', '01-01', 'red')
            ..commit('gggggggg2', '01-01', 'green');
      expect(accessOf(u).nextUnit(), '01-01/mutation');
      u.ledger.record(
        const LedgerRow.mutation(
          key: '01-01/mutation',
          hunksTried: 1,
          survivors: 0,
          seconds: 1,
        ),
      );
      expect(accessOf(u).nextUnit(), '01-01/snap');
    },
  );

  void withPlatforms() => useProfile(
    const HostProfile(
      platforms: PlatformsConfig(
        hosts: <String, PlatformHost>{},
        tests: <String>[],
        testCommand: 'just test',
        builds: <PlatformCommand>[],
      ),
    ),
  );

  void rung(RunUnit u, String sha, String phase) => u.store.update(
    (RunState s) => s.copyWith(
      commits: <TrailerCommit>[
        ...s.commits,
        TrailerCommit(sha, phase, <String, String>{
          'Topic': 'topic',
          'Chain': '01',
          'Step': '',
          'Phase': phase,
          'Review': '',
          'Finding': '',
          'Rung': '1',
        }),
      ],
    ),
  );

  test('with platforms, a chain-gate commit alone leaves the chain gate as the next unit (A17)', () {
    withPlatforms();
    final RunUnit u = allDone()..commit('eeeeeeee1', '', 'chain-gate');
    expect(accessOf(u).nextUnit(), 'chain-gate');
  });

  test('with platforms, the chain gate, platform-builds and route-walk commits finish the tiers (A17)', () {
    withPlatforms();
    final RunUnit u = allDone()
      ..commit('eeeeeeee1', '', 'chain-gate')
      ..commit('eeeeeeee2', '', 'platform-builds')
      ..commit('eeeeeeee3', '', 'route-walk');
    expect(accessOf(u).nextUnit(), 'review/spec');
  });

  test('with platforms, a rung on a platform tier adds the recheck tiers to the chain gate (A17)', () {
    withPlatforms();
    final RunUnit u = allDone()
      ..commit('eeeeeeee1', '', 'chain-gate')
      ..commit('eeeeeeee2', '', 'platform-builds')
      ..commit('eeeeeeee3', '', 'route-walk');
    rung(u, 'ffffffff1', 'platform-builds');
    expect(accessOf(u).nextUnit(), 'chain-gate');
    u
      ..commit('eeeeeeee4', '', 'chain-recheck-lint')
      ..commit('eeeeeeee5', '', 'chain-recheck-tests');
    expect(accessOf(u).nextUnit(), 'review/spec');
  });

  test(
    'without platforms, a rung on chain-gate adds no recheck tiers (A17)',
    () {
      final RunUnit u = allDone()..commit('eeeeeeee1', '', 'chain-gate');
      rung(u, 'ffffffff1', 'chain-gate');
      expect(accessOf(u).nextUnit(), 'review/spec');
    },
  );
}
