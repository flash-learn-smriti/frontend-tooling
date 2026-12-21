import 'package:analyzer/dart/analysis/results.dart';
import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:ws_runner/src/lint/change_set.dart';
import 'package:ws_runner/src/lint/test_doubles.dart';

typedef _Span = (int, int);

/// Whether [file] only swaps test doubles for imports of shared ones: it
/// removes at least one member-less `Mock`/`Fake` class, every other removed
/// line is blank or part of an import, and the added lines are only imports.
/// Such an edit cannot change what a test asserts.
bool isDoubleSwap(FileChange file) {
  final String? base = file.baseSource;
  if (base == null || file.removed.isEmpty) {
    return false;
  }
  final CompilationUnit unit = parseString(
    content: base,
    throwIfDiagnostics: false,
  ).unit;
  final List<_Span> doubles = <_Span>[
    for (final TestDouble d in testDoubles(unit))
      if (!d.hasMembers) (d.line, d.endLine),
  ];
  final List<_Span> imports = <_Span>[
    for (final ImportDirective i
        in unit.directives.whereType<ImportDirective>())
      (
        unit.lineInfo.getLocation(i.offset).lineNumber,
        unit.lineInfo.getLocation(i.end).lineNumber,
      ),
  ];
  bool within(List<_Span> spans, int line) =>
      spans.any((_Span s) => s.$1 <= line && line <= s.$2);
  return file.removed.any((ChangedLine l) => within(doubles, l.line)) &&
      file.removed.every(
        (ChangedLine l) =>
            l.text.trim().isEmpty ||
            within(doubles, l.line) ||
            within(imports, l.line),
      ) &&
      _onlyImports(file.added);
}

bool _onlyImports(List<ChangedLine> added) {
  final String text = added.map((ChangedLine l) => l.text).join('\n');
  if (text.trim().isEmpty) {
    return true;
  }
  final ParseStringResult parsed = parseString(
    content: text,
    throwIfDiagnostics: false,
  );
  return parsed.errors.isEmpty &&
      parsed.unit.declarations.isEmpty &&
      parsed.unit.directives.every((Directive d) => d is ImportDirective);
}
