import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:ws_runner/src/lint/change_set.dart';

const Set<String> _caseCalls = <String>{
  'test',
  'testWidgets',
  'blocTest',
  'goldenTest',
};
const Set<String> _groupCalls = <String>{'group'};

class _Case {
  const _Case(this.name, this.line, this.endLine, {required this.isGroup});

  final String name;
  final int line;
  final int endLine;
  final bool isGroup;

  bool encloses(int l) => line <= l && l <= endLine;
}

/// Whether [file] only removes test cases or groups that [listed] (the
/// step's `removes.tests`) names, with whatever setup they leave unused. It
/// adds nothing but blank lines, removes the declaration of at least one
/// listed case, removes a line inside a listed case only when it removes that
/// case's declaration too, and removes nothing inside a case it keeps. Such an
/// edit cannot weaken a test that stays.
bool onlyRemovesListedTests(FileChange file, List<String> listed) {
  final String? base = file.baseSource;
  if (base == null ||
      file.removed.isEmpty ||
      listed.isEmpty ||
      _addsCode(file)) {
    return false;
  }
  return _onlyRemovesListed(_casesIn(base), file.removed, listed.toSet());
}

bool _onlyRemovesListed(
  List<_Case> cases,
  List<ChangedLine> removed,
  Set<String> names,
) {
  final Set<int> removedLines = <int>{
    for (final ChangedLine l in removed) l.line,
  };
  bool removesListed = false;
  final Iterable<ChangedLine> codeLines = removed.where(
    (ChangedLine l) => l.text.trim().isNotEmpty,
  );
  for (final ChangedLine l in codeLines) {
    final List<_Case> around = <_Case>[
      for (final _Case c in cases)
        if (c.encloses(l.line)) c,
    ];
    if (_removesListedDeclaration(around, names, removedLines)) {
      removesListed = true;
    } else if (_touchesKeptCase(around, names)) {
      return false;
    }
  }
  return removesListed;
}

bool _addsCode(FileChange file) =>
    file.added.any((ChangedLine l) => l.text.trim().isNotEmpty);

bool _removesListedDeclaration(
  List<_Case> around,
  Set<String> names,
  Set<int> removedLines,
) => around.any(
  (_Case c) => names.contains(c.name) && removedLines.contains(c.line),
);

bool _touchesKeptCase(List<_Case> around, Set<String> names) =>
    around.any((_Case c) => !c.isGroup || names.contains(c.name));

/// Whether [file] leaves every case or group named in [names] untouched: no
/// removed line falls inside one of their spans in the base source.
bool keepsNamedCases(FileChange file, List<String> names) {
  final String? base = file.baseSource;
  if (base == null || names.isEmpty) {
    return false;
  }
  final List<_Case> cases = _casesIn(base);
  final Set<String> wanted = names.toSet();
  return !file.removed.any(
    (ChangedLine l) =>
        cases.any((_Case c) => wanted.contains(c.name) && c.encloses(l.line)),
  );
}

List<_Case> _casesIn(String source) {
  final CompilationUnit unit = parseString(
    content: source,
    throwIfDiagnostics: false,
  ).unit;
  final _CaseCollector collector = _CaseCollector(unit);
  unit.accept(collector);
  return collector.cases;
}

class _CaseCollector extends RecursiveAstVisitor<void> {
  _CaseCollector(this._unit);

  final CompilationUnit _unit;
  final List<_Case> cases = <_Case>[];

  @override
  void visitMethodInvocation(MethodInvocation node) {
    final String method = node.methodName.name;
    final bool isGroup = _groupCalls.contains(method);
    if (node.target == null && (isGroup || _caseCalls.contains(method))) {
      final String? name = _firstLiteral(node.argumentList.arguments);
      if (name != null) {
        cases.add(
          _Case(
            name,
            _unit.lineInfo.getLocation(node.offset).lineNumber,
            _unit.lineInfo.getLocation(node.end).lineNumber,
            isGroup: isGroup,
          ),
        );
      }
    }
    super.visitMethodInvocation(node);
  }
}

String? _firstLiteral(NodeList<Argument> arguments) {
  if (arguments.isEmpty || arguments.first is! Expression) {
    return null;
  }
  final Expression first = arguments.first as Expression;
  final Expression literal = first is AdjacentStrings
      ? first.strings.first
      : first;
  if (literal is! SingleStringLiteral || literal.isRaw || literal.isMultiline) {
    return null;
  }
  final String source = literal.toSource();
  return source.substring(1, source.length - 1);
}
