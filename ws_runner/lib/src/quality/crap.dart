import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/token.dart';
import 'package:analyzer/source/line_info.dart';
import 'package:ws_runner/src/quality/context.dart';
import 'package:ws_runner/src/quality/cyclomatic_complexity.dart';

List<List<int>> _childRanges(List<AstNode> functions, LineInfo lineInfo) {
  final List<List<int>> ranges = List<List<int>>.generate(
    functions.length,
    (_) => <int>[],
  );
  final List<int> stack = <int>[];
  for (int index = 0; index < functions.length; index++) {
    final AstNode function = functions[index];
    while (stack.isNotEmpty && functions[stack.last].end <= function.offset) {
      stack.removeLast();
    }
    if (stack.isNotEmpty) {
      ranges[stack.last]
        ..add(lineInfo.getLocation(function.offset).lineNumber)
        ..add(lineInfo.getLocation(function.end - 1).lineNumber);
    }
    stack.add(index);
  }
  return ranges;
}

Iterable<int> _linesSharedWithClosures(
  AstNode function,
  List<AstNode> functions,
  LineInfo lineInfo,
) sync* {
  for (final AstNode closure in functions.whereType<FunctionExpression>()) {
    if (closure.offset <= function.offset || closure.end > function.end) {
      continue;
    }
    final Token? before = closure.beginToken.previous;
    if (before == null || before.offset < function.offset) {
      continue;
    }
    final int line = lineInfo.getLocation(closure.offset).lineNumber;
    if (lineInfo.getLocation(before.offset).lineNumber == line) {
      yield line;
    }
  }
}

void checkCrap(QualityContext context) {
  final Object? lineEvidence = context.evidence['lines'];
  if (lineEvidence is! Map) {
    context.unavailable(
      'crap',
      'Coverage line evidence is missing or invalid.',
    );
    return;
  }
  final Map<String, Map<String, int>>? coverage = _parseCoverage(
    context,
    lineEvidence,
  );
  if (coverage == null) {
    return;
  }

  for (final String path in context.targets) {
    final Map<String, int>? lines = coverage[path];
    if (lines == null) {
      context.unavailable('crap', 'Coverage is missing for $path.');
      continue;
    }
    if (lines.isEmpty) {
      context.unavailable('crap', 'Coverage line evidence is empty for $path.');
      continue;
    }
    _checkFileCrap(context, path, lines);
  }
}

Map<String, Map<String, int>>? _parseCoverage(
  QualityContext context,
  Map<dynamic, dynamic> lineEvidence,
) {
  final Map<String, Map<String, int>> coverage = <String, Map<String, int>>{};
  for (final MapEntry<dynamic, dynamic> entry in lineEvidence.entries) {
    if (entry.key is! String || entry.value is! Map) {
      context.unavailable('crap', 'Coverage line evidence is invalid.');
      return null;
    }
    final Map<String, int>? lines = _parseFileLines(
      entry.value as Map<dynamic, dynamic>,
    );
    if (lines == null) {
      context.unavailable('crap', 'Coverage line evidence is invalid.');
      return null;
    }
    coverage[entry.key as String] = lines;
  }
  return coverage;
}

Map<String, int>? _parseFileLines(Map<dynamic, dynamic> fileLines) {
  final Map<String, int> lines = <String, int>{};
  for (final MapEntry<dynamic, dynamic> line in fileLines.entries) {
    final int? number = _lineNumber(line.key);
    if (number == null || !_isHitCount(line.value)) {
      return null;
    }
    lines['$number'] = line.value as int;
  }
  return lines;
}

int? _lineNumber(Object? key) {
  final int? number = key is String ? int.tryParse(key) : null;
  return number == null || number < 1 ? null : number;
}

bool _isHitCount(Object? value) => value is int && value >= 0;

void _checkFileCrap(
  QualityContext context,
  String path,
  Map<String, int> lines,
) {
  final List<AstNode> functions = context.functions(path).toList();
  final LineInfo lineInfo = context.unit(path).lineInfo;
  final List<List<int>> childRanges = _childRanges(functions, lineInfo);
  final Map<int, int> hitsByLine = <int, int>{
    for (final MapEntry<String, int> entry in lines.entries)
      int.parse(entry.key): entry.value,
  };
  for (
    int functionIndex = 0;
    functionIndex < functions.length;
    functionIndex++
  ) {
    final AstNode function = functions[functionIndex];
    final List<int> instrumented = _instrumentedLines(
      function,
      functions,
      childRanges[functionIndex],
      lineInfo,
      hitsByLine,
    );
    if (instrumented.isEmpty) {
      context.unavailable(
        'crap',
        'Coverage is missing for a callable in $path.',
      );
      continue;
    }
    final int hit = instrumented
        .where((int line) => hitsByLine[line]! > 0)
        .length;
    final double fraction = hit / instrumented.length;
    final double crap = _crapScore(cyclomaticComplexity(function), fraction);
    if (crap > 30) {
      context.report(
        'crap',
        path,
        function.offset,
        '${_callableName(function)} has CRAP ${crap.toStringAsFixed(1)} '
            '(limit 30).',
      );
    }
  }
}

List<int> _instrumentedLines(
  AstNode function,
  List<AstNode> functions,
  List<int> children,
  LineInfo lineInfo,
  Map<int, int> hitsByLine,
) {
  final List<int> instrumented = _ownInstrumentedLines(
    function,
    children,
    lineInfo,
    hitsByLine,
  );
  if (instrumented.isEmpty) {
    instrumented.addAll(
      _linesSharedWithClosures(
        function,
        functions,
        lineInfo,
      ).where(hitsByLine.containsKey).toSet(),
    );
  }
  return instrumented;
}

List<int> _ownInstrumentedLines(
  AstNode function,
  List<int> children,
  LineInfo lineInfo,
  Map<int, int> hitsByLine,
) {
  final int start = lineInfo.getLocation(function.offset).lineNumber;
  final int end = lineInfo.getLocation(function.end - 1).lineNumber;
  final List<int> instrumented = <int>[];
  int childIndex = 0;
  int line = start;
  while (line <= end) {
    while (childIndex < children.length && children[childIndex] <= line) {
      line = line > children[childIndex + 1]
          ? line
          : children[childIndex + 1] + 1;
      childIndex += 2;
    }
    if (line > end) {
      break;
    }
    if (hitsByLine.containsKey(line)) {
      instrumented.add(line);
    }
    line++;
  }
  return instrumented;
}

double _crapScore(int complexity, double fraction) {
  final double uncovered = 1 - fraction;
  return complexity * complexity * uncovered * uncovered * uncovered +
      complexity;
}

String _callableName(AstNode function) => switch (function) {
  FunctionDeclaration node => node.name.lexeme,
  MethodDeclaration node => node.name.lexeme,
  ConstructorDeclaration node => node.name?.lexeme ?? '<constructor>',
  _ => '<closure>',
};
