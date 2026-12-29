import 'dart:io';

import 'package:agentctl/src/agents/domain/entities/agent_entities.dart';
import 'package:agentctl/src/chain/domain/state_paths.dart';
import 'package:agentctl/src/workspace/data/io/io_file_store.dart';
import 'package:test/test.dart';

import '../_fixture.dart';
import '../support/chain_run_harness.dart';
import '../support/fake_github.dart';
import '../support/fake_runner.dart';

void main() {
  late Fixture f;
  late Directory origin;
  late StatePaths paths;

  setUp(() async {
    (f, origin) = await chainFixture();
    paths = StatePaths(
      Directory.systemTemp.createTempSync('agentctl_state_').path,
      files: const IoFileStore(),
    );
  });
  tearDown(() {
    f.dispose();
    origin.deleteSync(recursive: true);
    Directory(paths.dir).deleteSync(recursive: true);
  });

  test('a spent ladder halts, then a human fix re-runs gates first and finishes the chain (A20)', () async {
    final FakeGates gates = FakeGates()
      ..script['green'] = List<bool>.filled(10, false, growable: true);
    final FakeRunner runner = FakeRunner(
      (AgentSpec spec) => defaultAgent(f, spec),
    );
    final FakeGitHub github = FakeGitHub();
    expect(
      await chainRun(f, paths, runner: runner, gates: gates, gh: github).run(),
      1,
    );
    expect(github.events, contains('labels [agent:halted]'));
    expect(
      github.events.any((String e) => e.startsWith('comment ## ⛔')),
      isTrue,
    );
    await f.git(<String>['add', '-A']);
    await f.git(<String>[
      'commit',
      '-q',
      '-m',
      'fix by hand\n\nAgent-Topic: topic\nAgent-Chain: 01\nAgent-Step: 01-01\nAgent-Phase: human',
    ]);
    runner.calls.clear();
    gates.script['green'] = <bool>[];
    gates.calls.clear();
    expect(
      await chainRun(
        f,
        paths,
        runner: runner,
        gates: gates,
        gh: FakeGitHub(),
      ).run(),
      0,
    );
    expect(gates.calls.first, startsWith('green topic 01-01'));
    expect(
      runner.calls.where((AgentSpec s) => s.env['AGENT_KEY'] == '01-01/green'),
      isEmpty,
      reason: 'the gate passed after the human fix, so no implementer ran',
    );
  });
}
