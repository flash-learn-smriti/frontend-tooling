import 'package:agentctl/src/core/layout/construction_rules.dart';
import 'package:test/test.dart';

void main() {
  test('a legacy file that calls Repo( is reported with its line (A8)', () {
    expect(
      constructionIssues(<String, String>{
        'lib/src/legacy/thing.dart': 'void f() {\n  final r = Repo(a);\n}\n',
      }),
      <String>['lib/src/legacy/thing.dart:2: constructs Repo'],
    );
  });

  test('line numbers stay real after a multi-line block comment (A8)', () {
    expect(
      constructionIssues(<String, String>{
        'lib/src/legacy/thing.dart': '/* a\n b\n c */\nfinal r = Repo(a);\n',
      }),
      <String>['lib/src/legacy/thing.dart:4: constructs Repo'],
    );
  });

  test('a data/ file and a core/di/ file may construct (A8)', () {
    expect(
      constructionIssues(<String, String>{
        'lib/src/git/data/a.dart': 'final g = GitRepository(x);\n',
        'lib/src/core/di/b.dart': 'final g = GhCli(x);\n',
      }),
      isEmpty,
    );
  });

  test('lib/agentctl.dart may construct (A8)', () {
    expect(
      constructionIssues(<String, String>{
        'lib/agentctl.dart': 'final r = Repo(a);\n',
      }),
      isEmpty,
    );
  });

  test('orchestrator/entry.dart constructing BoardRepository is reported '
      '(A4)', () {
    expect(
      constructionIssues(<String, String>{
        'lib/src/orchestrator/entry.dart': 'final b = BoardRepository(a);\n',
      }),
      <String>['lib/src/orchestrator/entry.dart:1: constructs BoardRepository'],
    );
  });

  test(
    "the class's own constructor declaration is not a construction (A8)",
    () {
      expect(
        constructionIssues(<String, String>{
          'lib/src/legacy/repo.dart':
              'class Repo extends Base {\n'
              '  Repo(this.a) : super(a);\n'
              '  const Repo.named();\n'
              '}\n'
              'final x = Repo(1);\n',
        }),
        <String>['lib/src/legacy/repo.dart:5: constructs Repo'],
      );
    },
  );

  test('generated files and comments are ignored (A8)', () {
    const String generated = 'lib/src/model.${'g'}.dart';
    expect(
      constructionIssues(<String, String>{
        generated: 'final r = Repo(a);\n',
        'lib/src/legacy/c.dart': '// Repo(a)\nfinal s = 1; /* Git( */\n',
      }),
      isEmpty,
    );
  });

  test(
    'a name that only ends in a listed type (MyRepo() is not reported (A8)',
    () {
      expect(
        constructionIssues(<String, String>{
          'lib/src/legacy/d.dart': 'final a = MyRepo();\nfinal b = \$Git();\n',
        }),
        isEmpty,
      );
    },
  );

  const Map<String, String> adapterLines = <String, String>{
    'IoFileStore': 'final f = IoFileStore();\n',
    'SystemClock': 'final f = const SystemClock();\n',
    'IoProcessControl': 'final f = IoProcessControl(c);\n',
    'IoLockStore': 'final f = IoLockStore();\n',
    'IoConfigFiles': 'final f = IoConfigFiles(x);\n',
    'IoHostEnvironment': 'final f = IoHostEnvironment();\n',
  };

  test('a system adapter built outside data/, core/di/ and lib/agentctl.dart '
      'is reported (A4)', () {
    for (final MapEntry<String, String>(key: String type, value: String line)
        in adapterLines.entries) {
      expect(
        constructionIssues(<String, String>{
          'lib/src/gates/domain/x.dart': line,
        }),
        <String>['lib/src/gates/domain/x.dart:1: constructs $type'],
        reason: type,
      );
    }
  });

  test('a system adapter built in data/, core/di/ or lib/agentctl.dart '
      'is not reported (A4)', () {
    final String source = adapterLines.values.join();
    expect(
      constructionIssues(<String, String>{
        'lib/src/workspace/data/x.dart': source,
        'lib/src/core/di/x.dart': source,
        'lib/agentctl.dart': source,
      }),
      isEmpty,
    );
  });

  test('issues follow the listed type order, then line order (A8)', () {
    expect(
      constructionIssues(<String, String>{
        'lib/src/legacy/o.dart':
            'final g = Git(a);\nfinal r = Repo(b);\nfinal s = Repo(c);\n',
      }),
      <String>[
        'lib/src/legacy/o.dart:2: constructs Repo',
        'lib/src/legacy/o.dart:3: constructs Repo',
        'lib/src/legacy/o.dart:1: constructs Git',
      ],
    );
  });

  test(
    'every listed system type is reported outside the exempt places (A4)',
    () {
      const List<String> types = <String>[
        'Repo',
        'Git',
        'GhCli',
        'GhBoard',
        'ClaudeCli',
        'IoShell',
        'GitRepository',
        'GitHubRepository',
        'BoardRepository',
        'RunShLauncher',
        'IoFileStore',
        'SystemClock',
        'IoProcessControl',
        'IoLockStore',
        'IoConfigFiles',
        'IoHostEnvironment',
      ];
      for (final String type in types) {
        expect(
          constructionIssues(<String, String>{
            'lib/src/gates/domain/x.dart': 'final f = $type();\n',
          }),
          <String>['lib/src/gates/domain/x.dart:1: constructs $type'],
          reason: type,
        );
      }
    },
  );

  test('a file that does not declare the type reports a line starting with '
      'its call (A8)', () {
    expect(
      constructionIssues(<String, String>{
        'lib/src/legacy/e.dart': 'Repo(a).go();\n',
      }),
      <String>['lib/src/legacy/e.dart:1: constructs Repo'],
    );
  });

  test('a constructor name after code on the same line is a comment (A8)', () {
    expect(
      constructionIssues(<String, String>{
        'lib/src/legacy/f.dart': 'final s = 1; // Repo(a)\n',
      }),
      isEmpty,
    );
  });

  test('a constructor name inside a string literal is not a construction', () {
    expect(
      constructionIssues(<String, String>{
        'lib/src/legacy/g.dart':
            "final s = 'Repo(a)';\n"
            'final t = "say Git(x) now";\n'
            "final u = r'''\nIoShell()\n''';\n",
      }),
      isEmpty,
    );
  });

  test('a real construction beside a string literal is still reported', () {
    expect(
      constructionIssues(<String, String>{
        'lib/src/legacy/h.dart': "final s = 'Git(x)'; final r = Repo(a);\n",
      }),
      <String>['lib/src/legacy/h.dart:1: constructs Repo'],
    );
  });

  test('ponytail: a line-start call in the file that declares the type counts '
      'as its constructor', () {
    expect(
      constructionIssues(<String, String>{
        'lib/src/legacy/i.dart':
            'class Repo {\n'
            '  Repo(this.a);\n'
            '}\n'
            'void f() {\n'
            '  Repo(a).go();\n'
            '}\n',
      }),
      isEmpty,
    );
  });

  test('a constructor with a nested default argument in the declaring file '
      'is not a construction', () {
    expect(
      constructionIssues(<String, String>{
        'lib/src/legacy/j.dart':
            'class Repo {\n'
            '  Repo(this.a, {Duration d = const Duration(seconds: 1)}) : super();\n'
            '  Repo.open(a) {\n'
            '    print(a);\n'
            '  }\n'
            '}\n',
      }),
      isEmpty,
    );
  });

  test('a typed-parameter constructor declaration ending in ; is not a '
      'construction', () {
    expect(
      constructionIssues(<String, String>{
        'lib/src/legacy/k.dart': 'class Repo {\n  Repo(int a);\n}\n',
        'lib/src/legacy/l.dart':
            'class Repo {\n  const Repo({required int a});\n}\n',
        'lib/src/legacy/m.dart':
            'class Repo {\n  Repo(List<String>? a, [int b = 0]);\n}\n',
      }),
      isEmpty,
    );
  });

  test('an empty-parameter constructor declaration in the declaring file is '
      'not a construction', () {
    expect(
      constructionIssues(<String, String>{
        'lib/src/legacy/n.dart':
            'class Repo {\n  Repo();\n  const Repo.x();\n}\n',
      }),
      isEmpty,
    );
  });

  test('a construction inside a string interpolation is reported', () {
    expect(
      constructionIssues(<String, String>{
        'lib/src/legacy/p.dart': "final s = '\${Repo(a)}';\n",
      }),
      <String>['lib/src/legacy/p.dart:1: constructs Repo'],
    );
  });

  test('a multi-line call in a non-declaring file is reported at its first '
      'line', () {
    expect(
      constructionIssues(<String, String>{
        'lib/src/legacy/q.dart': 'final r = Repo(\n  a,\n);\n',
      }),
      <String>['lib/src/legacy/q.dart:1: constructs Repo'],
    );
  });
}
