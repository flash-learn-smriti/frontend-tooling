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
  if (base == null || file.removed.isEmpty || listed.isEmpty) {
    return false;
  }
  if (file.added.any((ChangedLine l) => l.text.trim().isNotEmpty)) {
    return false;
  }
  final CompilationUnit unit = parseString(
    content: base,
    throwIfDiagnostics: false,
  ).unit;
  final _CaseCollector collector = _CaseCollector(unit);
  unit.accept(collector);
  final Set<int> removedLines = <int>{
    for (final ChangedLine l in file.removed) l.line,
  };
  final Set<String> names = listed.toSet();
  bool removesListed = false;
  for (final ChangedLine l in file.removed) {
    if (l.text.trim().isEmpty) {
      continue;
    }
    final List<_Case> around = <_Case>[
      for (final _Case c in collector.cases)
        if (c.encloses(l.line)) c,
    ];
    final List<_Case> removedListed = <_Case>[
      for (final _Case c in around)
        if (names.contains(c.name) && removedLines.contains(c.line)) c,
    ];
    if (removedListed.isNotEmpty) {
      removesListed = true;
      continue;
    }
    if (around.any((_Case c) => !c.isGroup)) {
      return false;
    }
    if (around.any((_Case c) => names.contains(c.name))) {
      return false;
    }
  }
  return removesListed;
}

/// Whether [file] leaves every case or group named in [names] untouched: no
/// removed line falls inside one of their spans in the base source.
bool keepsNamedCases(FileChange file, List<String> names) {
  final String? base = file.baseSource;
  if (base == null || names.isEmpty) {
    return false;
  }
  final CompilationUnit unit = parseString(
    content: base,
    throwIfDiagnostics: false,
  ).unit;
  final _CaseCollector collector = _CaseCollector(unit);
  unit.accept(collector);
  final Set<String> wanted = names.toSet();
  return !file.removed.any(
    (ChangedLine l) => collector.cases.any(
      (_Case c) => wanted.contains(c.name) && c.encloses(l.line),
    ),
  );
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
