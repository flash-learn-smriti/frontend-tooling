import 'package:analyzer/dart/ast/ast.dart';

import 'package:ws_runner/src/lint/lint_rule.dart';
import 'package:ws_runner/src/lint/structure.dart';
import 'package:ws_runner/src/lint/test_rule.dart';

final RegExp _boundary = RegExp(
  r'^(apps|packages)/[^/]+/test/boundary/.+\.dart$',
);

/// `smriti/boundary-test-real`: a file under a member's `test/boundary/`
/// runs its package's own blocs, cubits and repositories for real. It
/// declares no `MockBloc`/`MockCubit` double, calls no `whenListen`, and
/// mocks no type named `…Bloc`, `…Cubit`, `…Repository` or
/// `…RepositoryInterface`; only what lies beyond the package is faked.
class BoundaryTestRealRule extends TestLintRule {
  const BoundaryTestRealRule()
    : super(
        id: 'smriti/boundary-test-real',
        covers: const <String>['smriti/boundary-test-real'],
      );

  @override
  bool appliesTo(String path) => _boundary.hasMatch(path);

  @override
  List<LintViolation> check(
    String path,
    String source, [
    CompilationUnit? unit,
  ]) {
    if (!source.contains('Mock') && !source.contains('whenListen')) {
      return const <LintViolation>[];
    }
    final CompilationUnit u = unit!;
    final List<(AstNode, String)> found = <(AstNode, String)>[];
    for (final ClassDeclaration c
        in u.declarations.whereType<ClassDeclaration>()) {
      final String name = c.namePart.typeName.lexeme;
      final String? superclass = superclassOf(c);
      if (superclass == 'MockBloc' || superclass == 'MockCubit') {
        found.add((
          c,
          '$name mocks a bloc or cubit; a boundary test runs the real one',
        ));
      } else if (superclass == 'Mock') {
        final String? mocked = _mockedBlocOrRepository(c);
        if (mocked != null) {
          found.add((
            c,
            '$name mocks $mocked; '
                'a boundary test fakes only what lies beyond the package',
          ));
        }
      }
    }
    for (final MethodInvocation m in topLevelCalls(u, const <String>{
      'whenListen',
    })) {
      found.add((
        m,
        "whenListen stubs a bloc's states; a boundary test drives the real bloc",
      ));
    }
    found.sort(_byOffset);
    return <LintViolation>[
      for (final (AstNode node, String message) in found)
        at(path, u, node, message),
    ];
  }
}

String? _mockedBlocOrRepository(ClassDeclaration c) {
  for (final NamedType t
      in c.implementsClause?.interfaces ?? const <NamedType>[]) {
    final String n = t.name.lexeme;
    if (_mockedSuffixes.any(n.endsWith)) {
      return n;
    }
  }
  return null;
}

const List<String> _mockedSuffixes = <String>[
  'Bloc',
  'Cubit',
  'Repository',
  'RepositoryInterface',
];

int _byOffset((AstNode, String) a, (AstNode, String) b) =>
    a.$1.offset.compareTo(b.$1.offset);
