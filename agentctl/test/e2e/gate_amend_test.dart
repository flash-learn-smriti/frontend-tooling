import 'dart:io';

import 'package:agentctl/src/agents/domain/entities/agent_entities.dart';
import 'package:agentctl/src/chain/domain/state_paths.dart';
import 'package:agentctl/src/workspace/data/io_file_store.dart';
import 'package:test/test.dart';

import '../_fixture.dart';
import '../support/chain_run_harness.dart';
import '../support/fake_github.dart';
import '../support/fake_runner.dart';

const _stepPath = 'docs/specs/topic/chains/01-first/01-01-a.md';
const _outside = 'packages/demo/lib/other.dart';
const _passing = 'already built';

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

  AgentOutcome dispute(AgentSpec spec) => result(spec, {
    'status': 'test_dispute',
    'summary': 'the gate is wrong',
    'notes': 'the spec forgot it',
  });

  AgentOutcome arbiter(AgentSpec spec) => result(spec, {
    'verdict': 'spec_wrong',
    'authority': 'D1',
    'reasoning': 'the step forgot it',
    'instructions': 'amend the step',
  });

  AgentOutcome amend(AgentSpec spec, String Function(String step) edit) =>
      result(spec, {
        'status': 'amended',
        'summary': 'Name what the step forgot.',
        'edits': [
          {'path': _stepPath, 'content': edit(f.ws.read(_stepPath))},
        ],
      });

  Future<int> run(FakeRunner runner, FakeGates gates) =>
      chainRun(f, paths, runner: runner, gates: gates, gh: FakeGitHub()).run();

  Future<List<String>> phases() async => [
    for (final c in await chainCommits(f))
      if (c.step == '01-01') c.phase!,
  ];

  test('a check-gate dispute over an unlisted file amends files: and the step '
      'finishes (A30)', () async {
    var disputed = false;
    final runner = FakeRunner((spec) {
      if (spec.role == 'fixer' && !disputed) {
        disputed = true;
        return dispute(spec);
      }
      if (spec.role == 'arbiter') return arbiter(spec);
      if (spec.role == 'plan-amender') {
        return amend(
          spec,
          (s) => s.replaceFirst(
            'files: [packages/demo/lib/demo.dart]',
            'files: [packages/demo/lib/demo.dart, $_outside]',
          ),
        );
      }
      return defaultAgent(f, spec);
    });
    final gates = FakeGates()
      ..script['check'] = [false, false]
      ..failure['check'] = {
        'outside_files': [_outside],
      };
    expect(await run(runner, gates), 0);
    final all = await phases();
    expect(all.sublist(all.indexOf('amend')).take(3), [
      'amend',
      'check-fix',
      'done',
    ]);
    expect(
      await f.git(['show', 'HEAD:$_stepPath']),
      contains('files: [packages/demo/lib/demo.dart, $_outside]'),
    );
  });

  test('a red-gate dispute over already-passing cases amends passes_at_red: '
      'and the step finishes (A30)', () async {
    f.write(
      _stepPath,
      f.ws
          .read(_stepPath)
          .replaceFirst(
            'cases: ["answers 42"]',
            'cases: ["answers 42", "$_passing"]',
          ),
    );
    await f.git(['commit', '-q', '-am', 'two cases']);
    await f.git(['push', '-q']);
    var disputed = false;
    final runner = FakeRunner((spec) {
      if (spec.role == 'test-writer' && !disputed) {
        disputed = true;
        return dispute(spec);
      }
      if (spec.role == 'arbiter') return arbiter(spec);
      if (spec.role == 'plan-amender') {
        return amend(
          spec,
          (s) => s.replaceFirst(
            '\nstubs:',
            '\npasses_at_red: ["$_passing"]\nstubs:',
          ),
        );
      }
      return defaultAgent(f, spec);
    });
    final gates = FakeGates()
      ..script['red'] = [false]
      ..failure['red'] = {
        'already_passing': [_passing],
      };
    expect(await run(runner, gates), 0);
    expect((await phases()).take(2), ['amend', 'red']);
    expect(
      await f.git(['show', 'HEAD:$_stepPath']),
      contains('passes_at_red: ["$_passing"]'),
    );
  });
}
