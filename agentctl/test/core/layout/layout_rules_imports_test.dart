import 'package:agentctl/src/core/layout/layout_rules.dart';
import 'package:test/test.dart';

void main() {
  test("a domain file importing its own area's data or presentation is "
      'reported with path and line (A6)', () {
    final List<String> issues = importIssues(<String, String>{
      'lib/src/plan/domain/a.dart':
          "import 'dart:async';\n"
          "import '../data/repo.dart';\n"
          "import 'package:agentctl/src/plan/presentation/view.dart';\n",
    });
    expect(issues, hasLength(2));
    expect(
      issues[0],
      allOf(
        startsWith('lib/src/plan/domain/a.dart:2: '),
        contains('lib/src/plan/data/repo.dart'),
      ),
    );
    expect(
      issues[1],
      allOf(
        startsWith('lib/src/plan/domain/a.dart:3: '),
        contains('lib/src/plan/presentation/view.dart'),
      ),
    );
  });

  test("a presentation file importing its own area's data is reported "
      '(A6)', () {
    final List<String> issues = importIssues(<String, String>{
      'lib/src/gates/presentation/p.dart':
          "import '../data/repo.dart';\n"
          "import '../domain/entity.dart';\n",
    });
    expect(issues, hasLength(1));
    expect(
      issues.single,
      allOf(
        startsWith('lib/src/gates/presentation/p.dart:1: '),
        contains('lib/src/gates/data/repo.dart'),
      ),
    );
  });

  test("an area file importing another area's data or presentation is "
      'reported; its domain is not (A6, A7)', () {
    final List<String> issues = importIssues(<String, String>{
      'lib/src/chain/data/c.dart':
          "import 'package:agentctl/src/plan/data/x.dart';\n"
          "import 'package:agentctl/src/plan/presentation/y.dart';\n"
          "import 'package:agentctl/src/plan/domain/z.dart';\n",
    });
    expect(issues, hasLength(2));
    expect(issues[0], startsWith('lib/src/chain/data/c.dart:1: '));
    expect(issues[0], contains('lib/src/plan/data/x.dart'));
    expect(issues[1], startsWith('lib/src/chain/data/c.dart:2: '));
    expect(issues[1], contains('lib/src/plan/presentation/y.dart'));
  });

  test('a core file importing any area is reported (A6)', () {
    final List<String> issues = importIssues(<String, String>{
      'lib/src/core/failure_bridge.dart':
          "import '../plan/domain/a.dart';\n"
          "import 'failure.dart';\n",
    });
    expect(issues, hasLength(1));
    expect(
      issues.single,
      allOf(
        startsWith('lib/src/core/failure_bridge.dart:1: '),
        contains('lib/src/plan/domain/a.dart'),
      ),
    );
  });

  test("a core/di file importing an area's domain, data or presentation "
      'raises nothing (A3)', () {
    expect(
      importIssues(<String, String>{
        'lib/src/core/di/root.dart':
            "import '../../chain/presentation/chain_run.dart';\n"
            "import '../../workspace/data/io_shell.dart';\n"
            "import '../../workspace/domain/workspace.dart';\n",
      }),
      isEmpty,
    );
  });

  test("a core/cli file importing an area's domain raises nothing (A3)", () {
    expect(
      importIssues(<String, String>{
        'lib/src/core/cli/base.dart':
            "import '../../workspace/domain/workspace.dart';\n",
      }),
      isEmpty,
    );
  });

  test("a core/cli file importing an area's data or presentation is "
      'reported as a non-domain import (A3)', () {
    final List<String> issues = importIssues(<String, String>{
      'lib/src/core/cli/base.dart':
          "import '../../workspace/data/io_shell.dart';\n"
          "import '../../chain/presentation/chain_run.dart';\n",
    });
    expect(issues, <String>[
      "lib/src/core/cli/base.dart:1: core/cli imports an area's non-domain file lib/src/workspace/data/io_shell.dart",
      "lib/src/core/cli/base.dart:2: core/cli imports an area's non-domain file lib/src/chain/presentation/chain_run.dart",
    ]);
  });

  test('relative and package:agentctl imports and exports are judged alike '
      '(A6)', () {
    final List<String> issues = importIssues(<String, String>{
      'lib/src/plan/domain/a.dart':
          "import '../data/r.dart';\n"
          "import 'package:agentctl/src/plan/data/r.dart';\n"
          "export '../data/r.dart';\n"
          "export 'package:agentctl/src/plan/data/r.dart';\n",
    });
    expect(issues, hasLength(4));
    for (int i = 0; i < 4; i++) {
      expect(issues[i], startsWith('lib/src/plan/domain/a.dart:${i + 1}: '));
      expect(issues[i], contains('lib/src/plan/data/r.dart'));
    }
  });

  test('files outside area folders, generated files, and dart: or '
      'third-party imports raise nothing (A7)', () {
    final List<String> issues = importIssues(<String, String>{
      'lib/src/orchestrator/run_chain.dart':
          "import 'package:agentctl/src/plan/data/x.dart';\n",
      'lib/src/spec.dart': "import 'plan/data/x.dart';\n",
      'lib/src/core/di/injector.freezed.dart':
          "import '../../plan/data/x.dart';\n",
      'lib/src/plan/domain/a.dart':
          "import 'dart:io';\n"
          "import 'package:path/path.dart';\n"
          "import 'package:agentctl/src/plan/domain/spec.dart';\n"
          "import '../../core/failure.dart';\n",
    });
    expect(issues, isEmpty);
  });
}
