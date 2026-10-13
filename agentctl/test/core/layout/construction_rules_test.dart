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

  test('lib/agentctl.dart and orchestrator/entry.dart may construct (A8)', () {
    expect(
      constructionIssues({
        'lib/agentctl.dart': 'final r = Repo(a);\n',
        'lib/src/orchestrator/entry.dart': 'final b = BoardRepository(a);\n',
      }),
      isEmpty,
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
}
