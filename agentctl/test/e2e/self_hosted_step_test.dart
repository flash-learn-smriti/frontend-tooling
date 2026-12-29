import 'dart:io';

import 'package:agentctl/src/agents/domain/entities/agent_entities.dart';
import 'package:agentctl/src/chain/domain/state_paths.dart';
import 'package:agentctl/src/workspace/data/io/io_file_store.dart';
import 'package:agentctl/src/workspace/domain/trailers.dart';
import 'package:agentctl/src/workspace/domain/trusted_root.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import '../_fixture.dart';
import '../support/chain_run_harness.dart';
import '../support/fake_github.dart';
import '../support/fake_runner.dart';

void main() {
  const String lib = 'tool/agentctl/lib/x.dart';
  const String hook = 'tool/agentctl/hooks/pre_edit.sh';
  const String test_ = 'tool/agentctl/test/x_test.dart';
  const String testBody =
      "import 'package:test/test.dart';\n\n"
      "void main() {\n  test('x answers', () => expect(1, 1));\n}\n";

  late Fixture f;
  late Directory origin;
  late StatePaths paths;
  late Directory trusted;
  late TrustedRoot root;
  late CheckGates gates;

  setUp(() async {
    (f, origin) = await chainFixture();
    paths = StatePaths(
      Directory.systemTemp.createTempSync('agentctl_state_').path,
      files: const IoFileStore(),
    );
    f
      ..write(
        'docs/specs/topic/requirements.md',
        f.ws
            .read('docs/specs/topic/requirements.md')
            .replaceFirst(
              'status: Draft\n',
              'status: Draft\nself_hosting: true\n',
            ),
      )
      ..delete('docs/specs/topic/chains/01-first/01-02-b.md')
      ..write(
        'docs/specs/topic/chains/01-first/01-01-a.md',
        stepFile2(
          fields: <String, String>{
            'packages': '[tool/agentctl]',
            'read': '[tool/agentctl/pubspec.yaml]',
            'files': '[$lib]',
            'tests': '\n  - file: $test_\n    cases: ["x answers"]',
            'verify': '["cd tool/agentctl && dart test test/x_test.dart"]',
            'commit': '"feat(agentctl): x"',
          },
        ),
      );
    f
      ..write(
        'tool/agentctl/pubspec.yaml',
        'name: agentctl\nversion: 0.28.0\ndev_dependencies:\n  test: any\n',
      )
      ..write('tool/agentctl/config.yaml', 'steps_per_day: 10\n')
      ..write(lib, 'int x() => 0;\n')
      ..write(hook, '#!/usr/bin/env zsh\n');
    await f.git(<String>['add', '.']);
    await f.git(<String>['commit', '-q', '-m', 'self hosting']);
    await f.git(<String>['push', '-q', 'origin', 'feat-topic:refs/heads/dev']);
    await f.git(<String>['push', '-q', 'origin', 'feat-topic']);
    await f.git(<String>['fetch', '-q', 'origin']);
    trusted = Directory.systemTemp.createTempSync('agentctl_trusted_');
    final String base = await f.git(<String>['rev-parse', 'origin/dev']);
    await f.git(<String>[
      'worktree',
      'add',
      '-q',
      '--detach',
      trusted.path,
      base,
    ]);
    root = TrustedRoot(trusted.path, base, files: const IoFileStore());
    gates = CheckGates(f.ws, p.join(trusted.path, 'tool/agentctl/config.yaml'));
  });
  tearDown(() async {
    await f.git(<String>['worktree', 'remove', '--force', trusted.path]);
    f.dispose();
    origin.deleteSync(recursive: true);
    Directory(paths.dir).deleteSync(recursive: true);
  });

  Future<List<String>> filesOf(String phase) async {
    final TrailerCommit c = (await chainCommits(f))
        .firstWhere((TrailerCommit c) => c.step == '01-01' && c.phase == phase);
    final String out = await f.git(<String>[
      'show',
      '--name-only',
      '--format=',
      c.sha,
    ]);
    return out.split('\n');
  }

  AgentOutcome agent(AgentSpec spec) {
    switch (spec.role) {
      case 'test-writer':
        f.write(test_, testBody);
      case 'implementer':
        f.write(lib, 'int x() => 1;\n');
      default:
        return defaultAgent(f, spec);
    }
    return result(spec, <String, Object?>{
      'status': 'done',
      'summary': '',
      'notes': '',
    });
  }

  test('a self-hosted tool/agentctl step goes red, green, polish, check and commits its files (A23)', () async {
    final List<String> log = <String>[];
    final int code = await chainRun(
      f,
      paths,
      runner: FakeRunner(agent),
      gates: gates,
      gh: FakeGitHub(),
      selfHosting: true,
      root: root,
      log: log,
    ).run();
    expect(code, 0, reason: log.join('\n'));
    expect(
      <String>[
        for (final String c in gates.calls) c.split(' ').take(3).join(' '),
      ],
      containsAllInOrder(<dynamic>[
        'red topic 01-01',
        'green topic 01-01',
        'polish topic 01-01',
        'check topic 01-01',
      ]),
    );
    expect(gates.checks.single.ok, isTrue, reason: gates.checks.single.summary);
    expect(await filesOf('red'), <String>[test_]);
    expect(await filesOf('green'), <String>[lib]);
    expect(await f.git(<String>['status', '--porcelain']), isEmpty);
  });
}
