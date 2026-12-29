import 'package:agentctl/src/core/layout/layout_rules.dart';
import 'package:test/test.dart';

void main() {
  test('a domain file importing its own area presentation gives the exact '
      'message', () {
    expect(
      importIssues(<String, String>{
        'lib/src/plan/domain/a.dart': "import '../presentation/v.dart';\n",
      }),
      <String>[
        'lib/src/plan/domain/a.dart:1: domain imports presentation file lib/src/plan/presentation/v.dart',
      ],
    );
  });

  test('a presentation file importing its own area data gives the exact '
      'message', () {
    expect(
      importIssues(<String, String>{
        'lib/src/gates/presentation/p.dart': "import '../data/repo.dart';\n",
      }),
      <String>[
        'lib/src/gates/presentation/p.dart:1: presentation imports data file lib/src/gates/data/repo.dart',
      ],
    );
  });

  test("a domain file importing another area's presentation is reported, its "
      'domain is not', () {
    expect(
      importIssues(<String, String>{
        'lib/src/plan/domain/a.dart':
            "import 'package:agentctl/src/gates/presentation/p.dart';\n"
            "import 'package:agentctl/src/gates/domain/d.dart';\n",
      }),
      <String>[
        "lib/src/plan/domain/a.dart:1: imports another area's non-domain file lib/src/gates/presentation/p.dart",
      ],
    );
  });

  test('a core file importing an area domain file is reported as an area '
      'import', () {
    expect(
      importIssues(<String, String>{
        'lib/src/core/failure_bridge.dart':
            "import 'package:agentctl/src/gates/domain/g.dart';\n",
      }),
      <String>[
        'lib/src/core/failure_bridge.dart:1: core imports area file lib/src/gates/domain/g.dart',
      ],
    );
  });

  test('a core file importing other core files raises nothing', () {
    expect(
      importIssues(<String, String>{
        'lib/src/core/cli/base.dart':
            "import '../result.dart';\n"
            "import 'package:agentctl/src/core/failure.dart';\n",
      }),
      isEmpty,
    );
  });

  test('a commented-out import is not read as a directive', () {
    expect(
      importIssues(<String, String>{
        'lib/src/plan/domain/a.dart': "// import '../data/repo.dart';\n",
      }),
      isEmpty,
    );
  });

  test('same-area data importing presentation, and layerless files, raise '
      'nothing', () {
    expect(
      importIssues(<String, String>{
        'lib/src/plan/data/d.dart': "import '../presentation/p.dart';\n",
        'lib/src/plan/domain/a.dart': "import '../util/x.dart';\n",
        'lib/src/plan/util/u.dart': "import '../data/repo.dart';\n",
      }),
      isEmpty,
    );
  });

  test('unknown folders and bad layers are reported in input order (A6)', () {
    expect(
      placementIssues(<String>[
        'lib/src/stuff/a.dart',
        'lib/src/plan/x.dart',
        'lib/src/stuff/b.dart',
      ]),
      <String>[
        'lib/src/stuff: not core or an area',
        'lib/src/plan/x.dart: not under domain/, data/ or presentation/',
      ],
    );
  });

  test(
    'a file named like a layer directly under an area is not in a layer',
    () {
      expect(placementIssues(<String>['lib/src/plan/domain.dart']), <String>[
        'lib/src/plan/domain.dart: not under domain/, data/ or presentation/',
      ]);
    },
  );

  test('files outside lib/src, and an empty list, raise nothing', () {
    expect(
      placementIssues(<String>[
        'lib/x.dart',
        'test/core/a.dart',
        'bin/main.dart',
      ]),
      isEmpty,
    );
    expect(placementIssues(<String>[]), isEmpty);
  });

  test('every area accepts files under its three layers', () {
    expect(
      placementIssues(<String>[
        'lib/src/plan/presentation/x.dart',
        'lib/src/gates/data/x.dart',
        'lib/src/chain/domain/x.dart',
        'lib/src/agents/data/x.dart',
        'lib/src/github/presentation/x.dart',
        'lib/src/workspace/domain/x.dart',
        'lib/src/reporting/data/x.dart',
        'lib/src/feature/presentation/run/x.dart',
      ]),
      isEmpty,
    );
  });

  test('the composition root may import an area presentation file', () {
    expect(
      importIssues(<String, String>{
        'lib/src/core/di/x.dart':
            "import 'package:agentctl/src/gates/presentation/p.dart';\n",
      }),
      isEmpty,
    );
  });

  test('core/cli importing an area presentation file gives the exact '
      'message', () {
    expect(
      importIssues(<String, String>{
        'lib/src/core/cli/c.dart':
            "import 'package:agentctl/src/gates/presentation/p.dart';\n",
      }),
      <String>[
        "lib/src/core/cli/c.dart:1: core/cli imports an area's non-domain file lib/src/gates/presentation/p.dart",
      ],
    );
  });

  test('core/cli importing an area domain file raises nothing', () {
    expect(
      importIssues(<String, String>{
        'lib/src/core/cli/c.dart':
            "import 'package:agentctl/src/gates/domain/d.dart';\n",
      }),
      isEmpty,
    );
  });
}
