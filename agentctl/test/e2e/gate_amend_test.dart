import 'dart:io';

import 'package:agentctl/src/agents/domain/entities/agent_entities.dart';
import 'package:agentctl/src/chain/domain/state_paths.dart';
import 'package:agentctl/src/workspace/data/io/io_file_store.dart';
import 'package:agentctl/src/workspace/domain/trailers.dart';
import 'package:test/test.dart';

import '../_fixture.dart';
import '../support/chain_run_harness.dart';
import '../support/fake_github.dart';
import '../support/fake_runner.dart';

const String _kStepPath = 'docs/specs/topic/chains/01-first/01-01-a.md';
const String _kOutside = 'packages/demo/lib/other.dart';
const String _kPassing = 'already built';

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

  AgentOutcome dispute(AgentSpec spec) => result(spec, <String, Object?>{
    'status': 'test_dispute',
    'summary': 'the gate is wrong',
    'notes': 'the spec forgot it',
  });

  AgentOutcome arbiter(AgentSpec spec) => result(spec, <String, Object?>{
    'verdict': 'spec_wrong',
    'authority': 'D1',
    'reasoning': 'the step forgot it',
    'instructions': 'amend the step',
  });

  AgentOutcome amend(AgentSpec spec, String Function(String step) edit) =>
      result(spec, <String, Object?>{
        'status': 'amended',
        'summary': 'Name what the step forgot.',
        'edits': <Map<String, String>>[
          <String, String>{
            'path': _kStepPath,
            'content': edit(f.ws.read(_kStepPath)),
          },
        ],
      });

  Future<int> run(FakeRunner runner, FakeGates gates) =>
      chainRun(f, paths, runner: runner, gates: gates, gh: FakeGitHub()).run();

  Future<List<String>> phases() async => <String>[
    for (final TrailerCommit c in await chainCommits(f))
      if (c.step == '01-01') c.phase!,
  ];

  test('a check-gate dispute over an unlisted file amends files: and the step '
      'finishes (A30)', () async {
    bool disputed = false;
    final FakeRunner runner = FakeRunner((AgentSpec spec) {
      if (spec.role == 'fixer' && !disputed) {
        disputed = true;
        return dispute(spec);
      }
      if (spec.role == 'arbiter') {
        return arbiter(spec);
      }
      if (spec.role == 'plan-amender') {
        return amend(
          spec,
          (String s) => s.replaceFirst(
            'files: [packages/demo/lib/demo.dart]',
            'files: [packages/demo/lib/demo.dart, $_kOutside]',
          ),
        );
      }
      return defaultAgent(f, spec);
    });
    final FakeGates gates = FakeGates()
      ..script['check'] = <bool>[false, false]
      ..failure['check'] = <String, Object?>{
        'outside_files': <String>[_kOutside],
      };
    expect(await run(runner, gates), 0);
    final List<String> all = await phases();
    expect(all.sublist(all.indexOf('amend')).take(3), <String>[
      'amend',
      'check-fix',
      'done',
    ]);
    expect(
      await f.git(<String>['show', 'HEAD:$_kStepPath']),
      contains('files: [packages/demo/lib/demo.dart, $_kOutside]'),
    );
  });

  test('a red-gate dispute over already-passing cases amends passes_at_red: '
      'and the step finishes (A30)', () async {
    f.write(
      _kStepPath,
      f.ws
          .read(_kStepPath)
          .replaceFirst(
            'cases: ["answers 42"]',
            'cases: ["answers 42", "$_kPassing"]',
          ),
    );
    await f.git(<String>['commit', '-q', '-am', 'two cases']);
    await f.git(<String>['push', '-q']);
    bool disputed = false;
    final FakeRunner runner = FakeRunner((AgentSpec spec) {
      if (spec.role == 'test-writer' && !disputed) {
        disputed = true;
        return dispute(spec);
      }
      if (spec.role == 'arbiter') {
        return arbiter(spec);
      }
      if (spec.role == 'plan-amender') {
        return amend(
          spec,
          (String s) => s.replaceFirst(
            '\nstubs:',
            '\npasses_at_red: ["$_kPassing"]\nstubs:',
          ),
        );
      }
      return defaultAgent(f, spec);
    });
    final FakeGates gates = FakeGates()
      ..script['red'] = <bool>[false]
      ..failure['red'] = <String, Object?>{
        'already_passing': <String>[_kPassing],
      };
    expect(await run(runner, gates), 0);
    expect((await phases()).take(2), <String>['amend', 'red']);
    expect(
      await f.git(<String>['show', 'HEAD:$_kStepPath']),
      contains('passes_at_red: ["$_kPassing"]'),
    );
  });
}
