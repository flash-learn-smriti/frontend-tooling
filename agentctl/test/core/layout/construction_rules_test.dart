import 'package:agentctl/src/core/layout/construction_rules.dart';
import 'package:test/test.dart';

void main() {
  test('a legacy file that calls Repo( is reported with its line (A8)', () {
    expect(
      constructionIssues({
        'lib/src/legacy/thing.dart': 'void f() {\n  final r = Repo(a);\n}\n',
      }),
      ['lib/src/legacy/thing.dart:2: constructs Repo'],
    );
  });

  test('line numbers stay real after a multi-line block comment (A8)', () {
    expect(
      constructionIssues({
        'lib/src/legacy/thing.dart': '/* a\n b\n c */\nfinal r = Repo(a);\n',
      }),
      ['lib/src/legacy/thing.dart:4: constructs Repo'],
    );
  });

  test('a data/ file and a core/di/ file may construct (A8)', () {
    expect(
      constructionIssues({
        'lib/src/git/data/a.dart': 'final g = GitRepository(x);\n',
        'lib/src/core/di/b.dart': 'final g = GhCli(x);\n',
      }),
      isEmpty,
    );
  });

  test('lib/agentctl.dart may construct (A8)', () {
    expect(
      constructionIssues({'lib/agentctl.dart': 'final r = Repo(a);\n'}),
      isEmpty,
    );
  });

  test('orchestrator/entry.dart constructing BoardRepository is reported '
      '(A4)', () {
    expect(
      constructionIssues({
        'lib/src/orchestrator/entry.dart': 'final b = BoardRepository(a);\n',
      }),
      ['lib/src/orchestrator/entry.dart:1: constructs BoardRepository'],
    );
  });

  test(
    "the class's own constructor declaration is not a construction (A8)",
    () {
      expect(
        constructionIssues({
          'lib/src/legacy/repo.dart':
              'class Repo extends Base {\n'
              '  Repo(this.a) : super(a);\n'
              '  const Repo.named();\n'
              '}\n'
              'final x = Repo(1);\n',
        }),
        ['lib/src/legacy/repo.dart:5: constructs Repo'],
      );
    },
  );

  test('generated files and comments are ignored (A8)', () {
    final generated = 'lib/src/model.${'g'}.dart';
    expect(
      constructionIssues({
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
        constructionIssues({
          'lib/src/legacy/d.dart': 'final a = MyRepo();\nfinal b = \$Git();\n',
        }),
        isEmpty,
      );
    },
  );

  const adapterLines = <String, String>{
    'IoFileStore': 'final f = IoFileStore();\n',
    'SystemClock': 'final f = const SystemClock();\n',
    'IoProcessControl': 'final f = IoProcessControl(c);\n',
    'IoLockStore': 'final f = IoLockStore();\n',
    'IoConfigFiles': 'final f = IoConfigFiles(x);\n',
    'IoHostEnvironment': 'final f = IoHostEnvironment();\n',
  };

  test('a system adapter built outside data/, core/di/ and lib/agentctl.dart '
      'is reported (A4)', () {
    for (final MapEntry(key: type, value: line) in adapterLines.entries) {
      expect(constructionIssues({'lib/src/gates/domain/x.dart': line}), [
        'lib/src/gates/domain/x.dart:1: constructs $type',
      ], reason: type);
    }
  });

  test('a system adapter built in data/, core/di/ or lib/agentctl.dart '
      'is not reported (A4)', () {
    final source = adapterLines.values.join();
    expect(
      constructionIssues({
        'lib/src/workspace/data/x.dart': source,
        'lib/src/core/di/x.dart': source,
        'lib/agentctl.dart': source,
      }),
      isEmpty,
    );
  });
}
