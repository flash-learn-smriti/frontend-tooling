import 'dart:io';

import 'package:agentctl/src/agents/domain/entities/agent_entities.dart';
import 'package:agentctl/src/chain/domain/state_paths.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/workspace/data/io/io_file_store.dart';
import 'package:test/test.dart';

import '../_fixture.dart';
import '../support/chain_run_harness.dart';
import '../support/fake_github.dart';
import '../support/fake_runner.dart';
import '../support/posix_only.dart';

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
    f
      ..delete('docs/specs/topic/chains/01-first/01-02-b.md')
      ..write(
        'docs/specs/topic/chains/01-first/01-01-a.md',
        stepFile2(
          fields: <String, String>{
            'tdd': 'none',
            'stubs': '',
            'tests': '',
            'verify': '["true"]',
          },
        ),
      )
      ..write('tool/agentctl/config.yaml', 'forbid_global: []\n');
    await f.git(<String>['add', '.']);
    await f.git(<String>['commit', '-qm', 'static']);
    await f.git(<String>['push', '-q', 'origin', 'feat-topic']);
  });
  tearDown(() {
    f.dispose();
    origin.deleteSync(recursive: true);
    Directory(paths.dir).deleteSync(recursive: true);
  });

  test(
    'a green gate failing on an outside file is retried and passes',
    skip: posixOnly('the step verify runs through zsh, which Windows lacks'),
    () async {
      final List<String> log = <String>[];
      final List<String> prompts = <String>[];
      int implementerCalls = 0;
      AgentOutcome agent(AgentSpec spec) {
        if (spec.role != 'implementer') {
          return defaultAgent(f, spec);
        }
        implementerCalls++;
        prompts.add(spec.prompt);
        f.write('packages/demo/lib/demo.dart', 'int answer() => 42;\n');
        if (implementerCalls == 1) {
          f.write('packages/demo/lib/extra.dart', 'int extra() => 1;\n');
        } else {
          f.delete('packages/demo/lib/extra.dart');
        }
        return result(spec, <String, Object?>{
          'status': 'done',
          'summary': '',
          'notes': '',
        });
      }

      final FakeRunner runner = FakeRunner(agent);
      final GreenGates gates = GreenGates(
        f.ws,
        f.ws.abs('tool/agentctl/config.yaml'),
      );
      final int code = await chainRun(
        f,
        paths,
        runner: runner,
        gates: gates,
        gh: FakeGitHub(),
        log: log,
      ).run();

      expect(code, 0, reason: log.join('\n'));
      expect(gates.greens, hasLength(2));
      expect(gates.greens.first.ok, isFalse);
      expect(gates.greens.first.data['outside_files'], <String>[
        'A packages/demo/lib/extra.dart',
      ]);
      expect(gates.greens.last.ok, isTrue);
      expect(
        prompts[1],
        contains('lib/ files outside files: A packages/demo/lib/extra.dart'),
      );
      expect(gates.checks.every((GateResult r) => r.ok), isTrue);
      expect(runner.calls.where((AgentSpec s) => s.role == 'fixer'), isEmpty);
    },
  );
}
