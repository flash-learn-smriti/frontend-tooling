import 'package:agentctl/src/chain/domain/entities/budgets.dart';
import 'package:agentctl/src/plan/domain/spec.dart';
import 'package:agentctl/src/plan/domain/step_size_rules.dart';
import 'package:agentctl/src/workspace/data/memory_file_store.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:test/test.dart';

import '../../support/plan_builders.dart';
import '../../support/recording_shell.dart';

void main() {
  List<String> filesIssues(String package, String dir, List<String> files) {
    final Workspace ws = Workspace(
      '/w',
      RecordingShell(),
      files: MemoryFileStore(),
    )..write('$dir/pubspec.yaml', 'name: x\n');
    final String source =
        '---\nid: 01-01\npackages: [$package]\n'
        'files:\n${files.map((String f) => '  - $f\n').join()}'
        'tests:\n  - file: $dir/test/a_test.dart\n    cases:\n'
        '      - "case"\n'
        "---\n# 01-01\n\n## Do\n\n- x\n\n## Don't\n\n- y\n";
    final Step step = Step.parse(
      'docs/specs/topic/chains/01-a/01-01-a.md',
      source,
    );
    ws.write(step.path, source);
    final Plan plan = planOf(<List<Step>>[
      <Step>[step],
    ], format: 4);
    return sizeIssues(ws, plan, step, const Budgets())
        .where((String m) => m.contains('files') || m.contains('hand-written'))
        .toList();
  }

  group('files: exemptions', () {
    test('the package AGENTS.md is not under lib/ yet raises no issue', () {
      expect(
        filesIssues('p', 'packages/p', <String>[
          'packages/p/lib/a.dart',
          'packages/p/AGENTS.md',
        ]),
        isEmpty,
      );
    });

    test('a file under test/support/ raises no issue', () {
      expect(
        filesIssues('p', 'packages/p', <String>[
          'packages/p/lib/a.dart',
          'packages/p/test/support/fake.dart',
        ]),
        isEmpty,
      );
    });

    test('AGENTS.md does not count toward the file limit', () {
      expect(
        filesIssues('p', 'packages/p', <String>[
          'packages/p/lib/a.dart',
          'packages/p/lib/b.dart',
          'packages/p/lib/c.dart',
          'packages/p/AGENTS.md',
        ]),
        isEmpty,
      );
    });

    test('agentctl accepts its AGENTS.md and test/support files', () {
      expect(
        filesIssues('tool/agentctl', 'tool/agentctl', <String>[
          'tool/agentctl/lib/src/a.dart',
          'tool/agentctl/AGENTS.md',
          'tool/agentctl/test/support/fake.dart',
        ]),
        isEmpty,
      );
    });

    test('another non-lib file is still outside the package lib/', () {
      expect(
        filesIssues('p', 'packages/p', <String>['packages/p/README.md']),
        orderedEquals(<dynamic>[contains("is not under the package's lib/")]),
      );
    });

    test('four lib files are still over the file limit', () {
      expect(
        filesIssues('p', 'packages/p', <String>[
          'packages/p/lib/a.dart',
          'packages/p/lib/b.dart',
          'packages/p/lib/c.dart',
          'packages/p/lib/d.dart',
        ]),
        orderedEquals(<dynamic>[contains('4 files: at most $maxFiles')]),
      );
    });
  });
}
