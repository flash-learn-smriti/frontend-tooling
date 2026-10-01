import 'dart:io';

import 'package:agentctl/src/shell.dart';
import 'package:agentctl/src/workspace.dart';
import 'package:path/path.dart' as p;

String stepFile({
  required String id,
  String tdd = 'strict',
  bool redOk = false,
  String extra = '',
  String stubs = 'int answer();',
}) =>
    '''
---
id: $id
title: Step $id
packages: [demo]
tdd: $tdd
workspace_red_ok: $redOk
decisions: [D1]
read: [packages/demo/pubspec.yaml]
${stubs.isEmpty ? '' : 'stubs: |\n  $stubs\n'}tests:
  - file: packages/demo/test/answer_${id.replaceAll('-', '_')}_test.dart
    cases: ["answers 42"]
verify: ["true"]
commit: "feat(demo): step $id"
$extra---

## Goal

Something.

## Do

- A thing.
''';

/// A git repository with one package and a two-step, one-chain plan.
class Fixture {
  Fixture._(this.dir, this.ws);

  static Future<Fixture> create() async {
    final dir = Directory.systemTemp.createTempSync('agentctl_');
    final ws = Workspace(dir.path, const IoShell());
    final f = Fixture._(dir, ws);
    f.write('packages/demo/pubspec.yaml', 'name: demo\nversion: 0.1.0\n');
    f.write('packages/demo/lib/demo.dart', 'int answer() => 0;\n');
    f.write('apps/smriti/pubspec.yaml', 'name: smriti\nversion: 1.2.3+4\n');
    f.write(
      'docs/_templates/spec_requirements.md',
      '# {{title}} {{version}} {{issue}}\n',
    );
    f.write('docs/specs/topic/requirements.md', _requirements);
    f.write(
      'docs/specs/topic/plan.md',
      '| # | Topic | Decision |\n| --- | --- | --- |\n| D1 | x | y |\n',
    );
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
