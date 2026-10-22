import 'dart:io';

import 'package:agentctl/src/chain/domain/phase.dart';
import 'package:agentctl/src/chain/presentation/chain_run.dart';
import 'package:agentctl/src/chain/presentation/phases/check_phase.dart';
import 'package:agentctl/src/chain/presentation/phases/deps_phase.dart';
import 'package:agentctl/src/chain/presentation/phases/green_phase.dart';
import 'package:agentctl/src/chain/presentation/phases/polish_phase.dart';
import 'package:agentctl/src/chain/presentation/phases/red_phase.dart';
import 'package:agentctl/src/chain/presentation/phases/snap_phase.dart';
import 'package:agentctl/src/chain/presentation/phases/step_pipeline.dart';
import 'package:agentctl/src/orchestrator/paths.dart';
import 'package:get_it/get_it.dart';
import 'package:test/test.dart';

import '../../../_fixture.dart';
import '../../../support/chain_run_harness.dart';
import '../../../support/fake_github.dart';
import '../../../support/fake_runner.dart';

void main() {
  late Fixture f;
  late Directory origin;
  late StatePaths paths;
  late FakeGates gates;

  setUp(() async {
    (f, origin) = await chainFixture();
    paths = StatePaths(
      Directory.systemTemp.createTempSync('agentctl_state_').path,
    );
    gates = FakeGates();
  });
  tearDown(() {
    f.dispose();
    origin.deleteSync(recursive: true);
    Directory(paths.dir).deleteSync(recursive: true);
  });

  GetIt scope() => chainRunScope(
    f,
    paths,
    runner: FakeRunner((spec) => defaultAgent(f, spec)),
    gates: gates,
    gh: FakeGitHub(),
  );

  Future<List<String>> gateNames({required bool goldens}) async {
    if (goldens) {
      f.write(
        'docs/specs/topic/chains/01-first/01-01-a.md',
        stepFile(
          id: '01-01',
          extra:
              'goldens: [packages/demo/test/goldens/tile_golden_test.dart]\n',
        ),
      );
      await f.git(['commit', '-qam', 'goldens']);
      await f.git(['push', '-q', 'origin', 'feat-topic']);
    }
    final code = await scope()<ChainRun>().run();
    expect(code, 0);
    return [
      for (final c in gates.calls)
        if (c.split(' ').contains('01-01')) c.split(' ').first,
    ];
  }

  test('the run scope holds six phases, one of each kind (A5)', () {
    final phases = scope().getAll<Phase>();
    expect(phases, hasLength(6));
    expect(phases.map((p) => p.runtimeType).toSet(), {
      DepsPhase,
      RedPhase,
      GreenPhase,
      SnapPhase,
      PolishPhase,
      CheckPhase,
    });
  });

  test(
    'the step pipeline of the run scope holds the phases in that order (A5)',
    () {
      final phases = scope()<StepPipeline>().phases;
      expect(phases.map((p) => p.runtimeType).toList(), [
        DepsPhase,
        RedPhase,
        GreenPhase,
        SnapPhase,
        PolishPhase,
        CheckPhase,
      ]);
      expect(phases.map((p) => p.order).toList(), [5, 10, 20, 30, 40, 50]);
    },
  );

  test('a strict step with goldens runs the red, green, snap, polish and check gates in that order (A5)', () async {
    expect(await gateNames(goldens: true), [
      'red',
      'green',
      'snap',
      'polish',
      'check',
    ]);
  });

  test('a strict step without goldens runs no snap gate (A5)', () async {
    expect(await gateNames(goldens: false), [
      'red',
      'green',
      'polish',
      'check',
    ]);
  });
}
