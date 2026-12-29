import 'dart:io';

import 'package:agentctl/src/chain/domain/entities/budgets.dart';
import 'package:agentctl/src/core/failure_bridge.dart';
import 'package:agentctl/src/plan/domain/plan_rules.dart';
import 'package:agentctl/src/plan/domain/spec.dart';
import 'package:agentctl/src/workspace/data/io/io_file_store.dart';
import 'package:agentctl/src/workspace/data/io/io_shell.dart';
import 'package:agentctl/src/workspace/data/repositories/config_repository.dart';
import 'package:agentctl/src/workspace/data/repositories/git_repository.dart';
import 'package:agentctl/src/workspace/domain/repo.dart';
import 'package:agentctl/src/workspace/domain/retry.dart';
import 'package:agentctl/src/workspace/domain/shell.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:path/path.dart' as p;

import 'support/function_clock.dart';

GitRepository gitFor(Workspace ws) => GitRepository(
  ws,
  InfraRetry(clock: FunctionClock(DateTime.now, (_) async {})),
);

Repo repoFor(Workspace ws, {String Function(String rel)? read}) => Repo(
  ws,
  environment: const <String, String>{},
  git: gitFor(ws),
  read: read,
);

Budgets budgetsOf(Fixture f) => ConfigRepository(
  f.ws.abs('tool/agentctl/config.yaml'),
  files: f.ws.files,
).budgets().orThrow();

List<String> planIssuesOf(
  Fixture f, {
  Budgets? budgets,
  Set<String> done = const <String>{},
}) => planIssues(
  f.ws,
  Plan.load(f.ws, 'topic'),
  budgets: budgets,
  done: done,
  config: ConfigRepository(
    f.ws.abs('tool/agentctl/config.yaml'),
    files: f.ws.files,
  ),
);

const String kFlutterPackageDeps =
    'dev_dependencies:\n  flutter_test:\n    sdk: flutter\n';

String stepFile({
  required String id,
  String tdd = 'strict',
  String extra = '',
  String stubs = 'int answer();',
}) => stepFile2(
  id: id,
  fields: <String, String>{
    'tdd': tdd,
    'stubs': stubs.isEmpty ? '' : '|\n  $stubs',
  },
).replaceFirst('\n---\n', '\n$extra---\n');

const String kPlan2 =
    '---\nformat: 2\n---\n'
    '| # | Topic | Decision |\n| --- | --- | --- |\n| D1 | x | y |\n';

const String kPlan4 =
    '---\nformat: 4\n---\n'
    '## Decisions\n\n- [[specs/topic/notes/d1_x|D1]]\n';

String stepFile2({
  String id = '01-01',
  Map<String, String> fields = const <String, String>{},
  String? body,
}) {
  final Map<String, String> all = <String, String>{
    'id': id,
    'title': 'Step $id',
    'packages': '[demo]',
    'tdd': 'strict',
    'decisions': '[D1]',
    'read': '[packages/demo/pubspec.yaml]',
    'files': '[packages/demo/lib/demo.dart]',
    'stubs': '|\n  int answer();',
    'tests':
        '\n  - file: packages/demo/test/answer_${id.replaceAll('-', '_')}_test.dart'
        '\n    cases: ["answers 42"]',
    'verify':
        '["cd packages/demo && flutter test --no-pub '
        'test/answer_${id.replaceAll('-', '_')}_test.dart", '
        '"cd packages/demo && dart analyze"]',
    'commit': '"feat(demo): step $id"',
    ...fields,
  }..removeWhere((_, String v) => v.isEmpty);
  return <String>[
    '---',
    for (final MapEntry<String, String> e in all.entries)
      '${e.key}: ${e.value}',
    '---',
    '',
    body ??
        '## Goal\n\nSomething.\n\n## Do\n\n- A thing.\n  - A detail.\n\n'
            "## Don't\n\n- Don't do the other thing.\n",
  ].join('\n');
}

class _FixtureShell implements Shell {
  const _FixtureShell();

  @override
  Future<ProcResult> run(String executable, List<String> args, {String? cwd}) =>
      runWithEnv(executable, args, cwd: cwd);

  @override
  Future<ProcResult> runWithEnv(
    String executable,
    List<String> args, {
    String? cwd,
    Map<String, String> env = const <String, String>{},
    Duration? timeout,
    Settle? settle,
  }) {
    if (executable == 'dart' && args.contains('tool/ws_runner/bin/ws.dart')) {
      return Future<ProcResult>.value(const ProcResult(0, '', ''));
    }
    return const IoShell().runWithEnv(
      executable,
      args,
      cwd: cwd,
      env: env,
      timeout: timeout,
      settle: settle,
    );
  }
}

class Fixture {
  Fixture._(this.dir, this.ws);

  static Future<Fixture> create() async {
    final Directory dir = Directory.systemTemp.createTempSync('agentctl_');
    final Workspace ws = Workspace(
      dir.path,
      const _FixtureShell(),
      files: const IoFileStore(),
    );
    final Fixture f = Fixture._(dir, ws)
      ..write(
        'packages/demo/pubspec.yaml',
        'name: demo\nversion: 0.1.0\n$kFlutterPackageDeps',
      )
      ..write('packages/demo/lib/demo.dart', 'int answer() => 0;\n')
      ..write(
        'apps/smriti/pubspec.yaml',
        'name: smriti\nversion: 1.2.3+4\n$kFlutterPackageDeps',
      )
      ..write(
        'docs/_templates/spec_requirements.md',
        '# {{title}} {{version}} {{issue}}\n',
      )
      ..write('docs/specs/topic/requirements.md', _kRequirements)
      ..write('docs/specs/topic/plan.md', kPlan2)
      ..write(
        'docs/specs/topic/chains/01-first/01-01-a.md',
        stepFile(id: '01-01'),
      )
      ..write(
        'docs/specs/topic/chains/01-first/01-02-b.md',
        stepFile(id: '01-02'),
      );
    await f.git(<String>['init', '-q', '-b', 'main']);
    await f.git(<String>['config', 'user.email', 't@t']);
    await f.git(<String>['config', 'user.name', 'Tester']);
    // ponytail: Pins `diff.mnemonicprefix` in the test repo so a developer's
    // git config cannot change the diff output the parsers read.
    await f.git(<String>['config', 'diff.mnemonicprefix', 'true']);
    await f.git(<String>['config', 'core.autocrlf', 'false']);
    await f.git(<String>['add', '.']);
    await f.git(<String>['commit', '-q', '-m', 'init']);
    return f;
  }

  final Directory dir;
  final Workspace ws;

  void write(String rel, String content) => ws.write(rel, content);

  void delete(String rel) => File(p.join(dir.path, rel)).deleteSync();

  Future<String> git(List<String> args) async {
    final ProcResult r = await ws.run('git', args);
    if (!r.ok) {
      throw StateError('git $args: ${r.output}');
    }
    return r.stdout.trim();
  }

  Future<String> lastSubject() => git(<String>['log', '-1', '--format=%s']);

  void dispose() => dir.deleteSync(recursive: true);
}

const String _kRequirements = '''
---
status: Draft
---
# Topic

| | |
| --- | --- |
| **Status** | Draft |
| **Last updated** | 2026-01-01 |
| **PR** | _none yet_ |

<!-- progress:start -->
_Not planned yet._
<!-- progress:end -->
''';
