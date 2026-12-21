import 'package:agentctl/src/plan/domain/lessons/agents_md_rule.dart';
import 'package:agentctl/src/plan/domain/spec.dart';
import 'package:agentctl/src/workspace/data/memory_file_store.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:test/test.dart';

import '../../../support/recording_shell.dart';

const String _kAgentsMdBulletIssue =
    'docs/specs/topic/chains/01-a/01-01-a.md: changes an AGENTS.md rule: '
    'list packages/p/AGENTS.md in files:';

void main() {
  Workspace newWs() =>
      Workspace('/w', RecordingShell(), files: MemoryFileStore())
        ..write('packages/p/pubspec.yaml', 'name: p\n');

  List<String> issuesFor({
    List<String> files = const <String>['packages/p/lib/src/a.dart'],
    List<String> packages = const <String>['p'],
    String deps = '',
    String extra = '',
    String doBullet = '- x',
    String dont = '- y',
  }) {
    final Workspace ws = newWs();
    final String source =
        '---\nid: 01-01\npackages: [${packages.join(', ')}]\n'
        'files:\n${files.map((String f) => '  - $f\n').join()}'
        '$deps$extra'
        "---\n# 01-01\n\n## Do\n\n$doBullet\n\n## Don't\n\n$dont\n";
    final Step step = Step.parse(
      'docs/specs/topic/chains/01-a/01-01-a.md',
      source,
    );
    return agentsMdIssues(ws, step);
  }

  group('agentsMdIssues', () {
    test('a step adding a dependency without AGENTS.md is not an issue', () {
      expect(issuesFor(deps: 'deps:\n  add: [foo]\n'), isEmpty);
    });

    test('a step that only edits the barrel is not an issue', () {
      expect(issuesFor(files: <String>['packages/p/lib/p.dart']), isEmpty);
    });

    test('a Do bullet starting with Export is not an issue', () {
      expect(issuesFor(doBullet: '- export the new class'), isEmpty);
    });

    test('a non-empty exports: field is not an issue', () {
      expect(issuesFor(extra: 'exports:\n  - src/a.dart\n'), isEmpty);
    });

    test('a step with only remove or upgrade deps and no export is fine', () {
      expect(
        issuesFor(deps: 'deps:\n  remove: [foo]\n  upgrade: [bar]\n'),
        isEmpty,
      );
    });

    test('a Do bullet naming AGENTS.md without listing it is an issue', () {
      expect(
        issuesFor(doBullet: '- Add the row to `AGENTS.md`'),
        orderedEquals(<dynamic>[_kAgentsMdBulletIssue]),
      );
    });

    test('a Do bullet naming AGENTS.md and listing it is clean', () {
      expect(
        issuesFor(
          files: <String>['packages/p/lib/src/a.dart', 'packages/p/AGENTS.md'],
          doBullet: '- Add the row to `AGENTS.md`',
        ),
        isEmpty,
      );
    });

    test("a Don't bullet naming AGENTS.md is not an issue", () {
      expect(issuesFor(dont: '- Do not touch `AGENTS.md`'), isEmpty);
    });

    test(
      'a Do line that is not a bullet and names AGENTS.md is not an issue',
      () {
        expect(issuesFor(doBullet: 'Read AGENTS.md first.'), isEmpty);
      },
    );

    test('a multi-package step is clean even when its Do names AGENTS.md', () {
      expect(
        issuesFor(
          packages: const <String>['p', 'q'],
          deps: 'deps:\n  add: [foo]\n',
          doBullet: '- Add the row to `AGENTS.md`',
        ),
        isEmpty,
      );
    });

    test('a step for an unknown package has no issues', () {
      final Workspace ws = Workspace(
        '/w',
        RecordingShell(),
        files: MemoryFileStore(),
      );
      final Step step = Step.parse(
        'docs/specs/topic/chains/01-a/01-01-a.md',
        '---\nid: 01-01\npackages: [q]\nfiles:\n  - packages/q/lib/q.dart\n'
            "---\n# 01-01\n\n## Do\n\n- x\n\n## Don't\n\n- y\n",
      );
      expect(agentsMdIssues(ws, step), isEmpty);
    });
  });
}
