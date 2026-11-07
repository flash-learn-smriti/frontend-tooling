import 'dart:io';

import 'package:agentctl/src/chain/domain/entities/budgets.dart';
import 'package:agentctl/src/core/failure_bridge.dart';
import 'package:agentctl/src/plan/domain/plan_rules.dart';
import 'package:agentctl/src/plan/domain/spec.dart';
import 'package:agentctl/src/workspace/data/io_file_store.dart';
import 'package:agentctl/src/workspace/data/io_shell.dart';
import 'package:agentctl/src/workspace/data/repositories/config_repository.dart';
import 'package:agentctl/src/workspace/data/repositories/git_repository.dart';
import 'package:agentctl/src/workspace/domain/repo.dart';
import 'package:agentctl/src/workspace/domain/retry.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:path/path.dart' as p;

import 'support/function_clock.dart';

/// The [GitRepository] over [ws] the tests hand to the code under test; its
/// retries do not sleep.
GitRepository gitFor(Workspace ws) => GitRepository(
  ws,
  InfraRetry(clock: FunctionClock(DateTime.now, (_) async {})),
);

/// A [Repo] over [ws] backed by [gitFor]; [read] overrides file reads.
Repo repoFor(Workspace ws, {String Function(String rel)? read}) =>
    Repo(ws, environment: const {}, git: gitFor(ws), read: read);

/// The budgets [f]'s workspace config declares.
Budgets budgetsOf(Fixture f) => ConfigRepository(
  f.ws.abs('tool/agentctl/config.yaml'),
  files: f.ws.files,
).budgets().orThrow();

/// The issues [planIssues] finds in [f]'s `topic` plan; [budgets] overrides the
/// config's, and [done] names the steps already run.
List<String> planIssuesOf(
  Fixture f, {
  Budgets? budgets,
  Set<String> done = const {},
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

/// What makes a fixture package a Flutter one, so the gates run `flutter test`
/// (the fake shells answer) and not `dart test`.
const flutterPackageDeps =
    'dev_dependencies:\n  flutter_test:\n    sdk: flutter\n';

/// A step of the fixture's format-2 plan; [extra] adds frontmatter lines.
String stepFile({
  required String id,
  String tdd = 'strict',
  String extra = '',
  String stubs = 'int answer();',
}) => stepFile2(
  id: id,
  fields: {'tdd': tdd, 'stubs': stubs.isEmpty ? '' : '|\n  $stubs'},
).replaceFirst('\n---\n', '\n$extra---\n');

/// plan.md of a format-2 plan with Decision D1.
const plan2 =
    '---\nformat: 2\n---\n'
    '| # | Topic | Decision |\n| --- | --- | --- |\n| D1 | x | y |\n';

/// plan.md of a format-4 plan: its Decisions are a link to a note, no table.
const plan4 =
    '---\nformat: 4\n---\n'
    '## Decisions\n\n- [[specs/topic/notes/d1_x|D1]]\n';

/// A format-2 step; [fields] and [body] replace the defaults they name.
String stepFile2({
  String id = '01-01',
  Map<String, String> fields = const {},
  String? body,
}) {
  final all = {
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
  }..removeWhere((_, v) => v.isEmpty);
  return [
    '---',
    for (final e in all.entries) '${e.key}: ${e.value}',
    '---',
    '',
    body ??
        '## Goal\n\nSomething.\n\n## Do\n\n- A thing.\n  - A detail.\n\n'
            "## Don't\n\n- Don't do the other thing.\n",
  ].join('\n');
}

/// A git repository with one package and a two-step, one-chain format-2 plan.
class Fixture {
  Fixture._(this.dir, this.ws);

  static Future<Fixture> create() async {
    final dir = Directory.systemTemp.createTempSync('agentctl_');
    final ws = Workspace(dir.path, const IoShell(), files: const IoFileStore());
    final f = Fixture._(dir, ws);
    f.write(
      'packages/demo/pubspec.yaml',
      'name: demo\nversion: 0.1.0\n$flutterPackageDeps',
    );
    f.write('packages/demo/lib/demo.dart', 'int answer() => 0;\n');
    f.write(
      'apps/smriti/pubspec.yaml',
      'name: smriti\nversion: 1.2.3+4\n$flutterPackageDeps',
    );
    f.write(
      'docs/_templates/spec_requirements.md',
      '# {{title}} {{version}} {{issue}}\n',
    );
    f.write('docs/specs/topic/requirements.md', _requirements);
    f.write('docs/specs/topic/plan.md', plan2);
    f.write(
      'docs/specs/topic/chains/01-first/01-01-a.md',
      stepFile(id: '01-01'),
    );
    f.write(
      'docs/specs/topic/chains/01-first/01-02-b.md',
      stepFile(id: '01-02'),
    );
    await f.git(['init', '-q', '-b', 'main']);
    await f.git(['config', 'user.email', 't@t']);
    await f.git(['config', 'user.name', 'Tester']);
    // A developer's git config must not change what the diff parsers read.
    await f.git(['config', 'diff.mnemonicprefix', 'true']);
    await f.git(['add', '.']);
    await f.git(['commit', '-q', '-m', 'init']);
    return f;
  }

  final Directory dir;
  final Workspace ws;

  void write(String rel, String content) => ws.write(rel, content);

  void delete(String rel) => File(p.join(dir.path, rel)).deleteSync();

  Future<String> git(List<String> args) async {
    final r = await ws.run('git', args);
    if (!r.ok) throw StateError('git $args: ${r.output}');
    return r.stdout.trim();
  }

  Future<String> lastSubject() => git(['log', '-1', '--format=%s']);

  void dispose() => dir.deleteSync(recursive: true);
}

const _requirements = '''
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
