import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';

const Set<String> _doubleBases = <String>{
  'Mock',
  'Fake',
  'MockBloc',
  'MockCubit',
};
const Set<String> _entryPoints = <String>{'main', 'testExecutable'};
final RegExp _spaces = RegExp(r'\s');

/// A top-level mock or fake class: its [name], the types it [doubles] as
/// written, its 1-based first [line] and [endLine], and whether it
/// [hasMembers] of its own.
class TestDouble {
  const TestDouble({
    required this.name,
    required this.doubles,
    required this.line,
    required this.endLine,
    required this.hasMembers,
  });

  final String name;
  final String doubles;
  final int line;
  final int endLine;
  final bool hasMembers;
}

/// Every top-level class in [unit] that extends `Mock`, `Fake`, `MockBloc` or
/// `MockCubit` and implements a type.
List<TestDouble> testDoubles(CompilationUnit unit) => <TestDouble>[
  for (final ClassDeclaration c
      in unit.declarations.whereType<ClassDeclaration>())
    if (_doubleBases.contains(c.extendsClause?.superclass.name.lexeme))
      if (c.implementsClause case final ImplementsClause implemented)
        TestDouble(
          name: c.namePart.typeName.lexeme,
          doubles: implemented.interfaces
              .map((NamedType t) => t.toSource().replaceAll(_spaces, ''))
              .join(','),
          line: unit.lineInfo.getLocation(c.offset).lineNumber,
          endLine: unit.lineInfo.getLocation(c.end).lineNumber,
          hasMembers: c.body.members.isNotEmpty,
        ),
];

/// The names a shared test file in [source] offers, in source order: public
/// `Mock*` and `Fake*` classes and public top-level functions other than `main`
/// and `testExecutable`.
List<String> sharedTestNames(String source) => <String>[
  for (final CompilationUnitMember d in parseString(
    content: source,
    throwIfDiagnostics: false,
  ).unit.declarations)
    ?_sharedName(d),
];

String? _sharedName(CompilationUnitMember declaration) {
  switch (declaration) {
    case final ClassDeclaration c:
      final String name = c.namePart.typeName.lexeme;
      return name.startsWith('Mock') || name.startsWith('Fake') ? name : null;
    case final FunctionDeclaration f when !f.isGetter && !f.isSetter:
      final String name = f.name.lexeme;
      return name.startsWith('_') || _entryPoints.contains(name) ? null : name;
    default:
      return null;
  }
}
