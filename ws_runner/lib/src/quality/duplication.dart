import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/token.dart';
import 'package:analyzer/source/line_info.dart';
import 'package:ws_runner/src/quality/context.dart';

const int _mask = 0xffffffffffffffff;
const int _base = 0x100000001b3;

void checkDuplication(QualityContext context) {
  final Map<int, List<_Occurrence>> occurrences = <int, List<_Occurrence>>{};
  final Object? changedEvidence = context.evidence['changedLines'];
  final Map<String, Set<int>>? changedByPath = _changedLines(
    context,
    changedEvidence,
  );
  final Map<int, List<_Occurrence>> changedOccurrences =
      <int, List<_Occurrence>>{};
  final Map<String, List<_Token>> tokensByPath = <String, List<_Token>>{};
  for (final String path in context.sources.keys) {
    final List<_Token> tokens = <_Token>[];
    int lastEnd = -1;
    for (final AstNode function in context.functions(path)) {
      if (function.offset < lastEnd) {
        continue;
      }
      lastEnd = function.end;
      final List<_Token> functionTokens = _tokens(
        function,
        context.unit(path).lineInfo,
      );
      tokens.addAll(functionTokens);
      _index(functionTokens, path, occurrences, 80);
      if (changedByPath != null) {
        _index(functionTokens, path, changedOccurrences, 20);
      }
    }
    tokensByPath[path] = tokens;
  }
  _reportRuns(
    context,
    occurrences,
    'Duplicate code: at least 80 normalized consecutive tokens',
  );

  final Object? changed = changedEvidence;
  if (changed == null) {
    return;
  }
  if (changed is! Map) {
    context.unavailable(
      'duplication',
      'changedLines must map paths to line lists',
    );
    return;
  }
  if (changedByPath == null) {
    return;
  }
  final Map<String, Set<int>> duplicatedOffsets = _changedDuplicateOffsets(
    changedOccurrences,
    changedByPath,
  );
  _reportChangedDuplicates(
    context,
    tokensByPath,
    changedByPath,
    duplicatedOffsets,
  );
}

Map<String, Set<int>>? _changedLines(QualityContext context, Object? evidence) {
  if (evidence is! Map) {
    return null;
  }
  final Map<String, Set<int>> result = <String, Set<int>>{};
  for (final MapEntry<dynamic, dynamic> entry in evidence.entries) {
    if (entry.key is! String ||
        entry.value is! List ||
        (entry.value as List<Object?>).any(
          (Object? line) => line is! int || line < 1,
        )) {
      context.unavailable(
        'duplication',
        'changedLines contains invalid entries',
      );
      return null;
    }
    result[entry.key as String] = (entry.value as List<Object?>)
        .cast<int>()
        .toSet();
  }
  return result;
}

Map<String, Set<int>> _changedDuplicateOffsets(
  Map<int, List<_Occurrence>> changedOccurrences,
  Map<String, Set<int>> changedByPath,
) {
  final Map<String, Set<int>> result = <String, Set<int>>{};
  for (final List<_Occurrence> matches in changedOccurrences.values) {
    final List<_Occurrence> exact = matches
        .where(
          (_Occurrence occurrence) => _sameWindow(occurrence, matches.first),
        )
        .toList();
    if (exact.length < 2 || !_hasDistinct(exact)) {
      continue;
    }
    for (final _Occurrence occurrence in exact) {
      _markChangedTokens(
        result,
        occurrence,
        changedByPath[occurrence.path] ?? <int>{},
      );
    }
  }
  return result;
}

void _markChangedTokens(
  Map<String, Set<int>> result,
  _Occurrence occurrence,
  Set<int> lines,
) {
  for (final _Token token in occurrence.window) {
    if (lines.contains(token.line)) {
      result.putIfAbsent(occurrence.path, () => <int>{}).add(token.offset);
    }
  }
}

void _reportChangedDuplicates(
  QualityContext context,
  Map<String, List<_Token>> tokensByPath,
  Map<String, Set<int>> changedByPath,
  Map<String, Set<int>> duplicatedOffsets,
) {
  for (final MapEntry<String, List<_Token>> entry in tokensByPath.entries) {
    final Set<int> changedLines = changedByPath[entry.key] ?? <int>{};
    if (changedLines.isEmpty) {
      continue;
    }
    final Set<int> duplicatedLines = _duplicatedChangedLines(
      entry.value,
      changedLines,
      duplicatedOffsets[entry.key] ?? <int>{},
    );
    if (duplicatedLines.length / changedLines.length > 0.03) {
      context.report(
        'duplication',
        entry.key,
        entry.value
            .firstWhere((_Token token) => duplicatedLines.contains(token.line))
            .offset,
        'Duplicate changed code: ${duplicatedLines.length}/${changedLines.length} changed lines (>3%)',
      );
    }
  }
}

Set<int> _duplicatedChangedLines(
  List<_Token> tokens,
  Set<int> changedLines,
  Set<int> duplicated,
) {
  final Set<int> result = <int>{};
  for (final MapEntry<int, List<_Token>> line in _tokensOnLines(
    tokens,
    changedLines,
  ).entries) {
    if (duplicated.contains(line.value.first.offset) &&
        duplicated.contains(line.value.last.offset)) {
      result.add(line.key);
    }
  }
  return result;
}

Map<int, List<_Token>> _tokensOnLines(List<_Token> tokens, Set<int> lines) {
  final Map<int, List<_Token>> result = <int, List<_Token>>{};
  for (final _Token token in tokens) {
    if (lines.contains(token.line)) {
      result.putIfAbsent(token.line, () => <_Token>[]).add(token);
    }
  }
  return result;
}

bool _sameWindow(_Occurrence a, _Occurrence b) {
  if (a.length != b.length) {
    return false;
  }
  for (int i = 0; i < a.length; i++) {
    if (a.tokens[a.index + i].value != b.tokens[b.index + i].value) {
      return false;
    }
  }
  return true;
}

bool _hasDistinct(List<_Occurrence> matches) {
  if (matches.length < 2) {
    return false;
  }
  final _Occurrence first = matches.first;
  return matches
      .skip(1)
      .any(
        (_Occurrence other) =>
            first.path != other.path ||
            first.start >= other.end ||
            other.start >= first.end,
      );
}

void _reportRuns(
  QualityContext context,
  Map<int, List<_Occurrence>> index,
  String message,
) {
  final Map<String, List<_Occurrence>> ranges = _distinctRanges(index);
  for (final MapEntry<String, List<_Occurrence>> entry in ranges.entries) {
    _reportPathRuns(context, entry.key, entry.value, message);
  }
}

Map<String, List<_Occurrence>> _distinctRanges(
  Map<int, List<_Occurrence>> index,
) {
  final Map<String, List<_Occurrence>> ranges = <String, List<_Occurrence>>{};
  for (final List<_Occurrence> matches in index.values) {
    if (!_hasDistinct(matches)) {
      continue;
    }
    for (final _Occurrence occurrence in matches) {
      ranges
          .putIfAbsent(occurrence.path, () => <_Occurrence>[])
          .add(occurrence);
    }
  }
  return ranges;
}

void _reportPathRuns(
  QualityContext context,
  String path,
  List<_Occurrence> occurrences,
  String message,
) {
  if (!context.targets.contains(path)) {
    return;
  }
  occurrences.sort(
    (_Occurrence a, _Occurrence b) => a.start.compareTo(b.start),
  );
  for (final int start in _runStarts(occurrences)) {
    context.report('duplication', path, start, message);
  }
}

List<int> _runStarts(List<_Occurrence> sorted) {
  final List<int> starts = <int>[];
  int runEnd = -1;
  for (final _Occurrence occurrence in sorted) {
    if (starts.isEmpty || occurrence.start > runEnd) {
      starts.add(occurrence.start);
      runEnd = occurrence.end;
    } else if (occurrence.end > runEnd) {
      runEnd = occurrence.end;
    }
  }
  return starts;
}

List<_Token> _tokens(AstNode node, LineInfo lineInfo) {
  final List<_Token> result = <_Token>[];
  Token? token = node is AnnotatedNode
      ? node.firstTokenAfterCommentAndMetadata
      : node.beginToken;
  while (token != null && !token.isEof && token.offset < node.end) {
    if (token is! CommentToken && token.lexeme.isNotEmpty) {
      final String normalized = token.type.name.startsWith('IDENTIFIER')
          ? 'id'
          : token.lexeme;
      result.add(
        _Token(
          normalized,
          token.offset,
          lineInfo.getLocation(token.offset).lineNumber,
        ),
      );
    }
    token = token.next;
  }
  return result;
}

void _index(
  List<_Token> tokens,
  String path,
  Map<int, List<_Occurrence>> index,
  int length,
) {
  if (tokens.length < length) {
    return;
  }
  int hash = 0;
  int power = 1;
  for (int i = 1; i < length; i++) {
    power = (power * _base) & _mask;
  }
  for (int i = 0; i < length; i++) {
    hash = (hash * _base + tokens[i].value.hashCode) & _mask;
  }
  for (int start = 0; start + length <= tokens.length; start++) {
    if (start > 0) {
      hash = (hash - tokens[start - 1].value.hashCode * power) & _mask;
      hash = (hash * _base + tokens[start + length - 1].value.hashCode) & _mask;
    }
    index
        .putIfAbsent(hash, () => <_Occurrence>[])
        .add(_Occurrence(path, tokens, start, length));
  }
}

class _Token {
  const _Token(this.value, this.offset, this.line);
  final String value;
  final int offset;
  final int line;
}

class _Occurrence {
  const _Occurrence(this.path, this.tokens, this.index, this.length);
  final String path;
  final List<_Token> tokens;
  final int index;
  final int length;
  Iterable<_Token> get window => tokens.skip(index).take(length);
  int get start => tokens[index].offset;
  int get end => tokens[index + length - 1].offset + 1;
}
