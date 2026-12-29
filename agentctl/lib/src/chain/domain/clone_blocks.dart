import 'dart:convert';

import 'package:crypto/crypto.dart';

final class CloneBlock {
  const CloneBlock({
    required this.file,
    required this.line,
    required this.otherFile,
    required this.otherLine,
    required this.lines,
    required this.text,
  });

  final String file;
  final int line;
  final String otherFile;
  final int otherLine;
  final int lines;
  final String text;

  String get id =>
      'C-${sha1.convert(utf8.encode('$file\n$text')).toString().substring(0, 8)}';
}

final RegExp _hunk = RegExp(r'^@@ -\d+(?:,\d+)? \+(\d+)(?:,(\d+))? @@');

Map<String, Set<int>> addedLineNumbers(String diff) {
  final Map<String, Set<int>> added = <String, Set<int>>{};
  String? path;
  for (final String line in diff.split('\n')) {
    if (line.startsWith('+++ ')) {
      path = line.startsWith('+++ b/') ? line.substring(6).trimRight() : null;
      continue;
    }
    final RegExpMatch? hunk = _hunk.firstMatch(line);
    if (hunk == null || path == null) {
      continue;
    }
    final int first = int.parse(hunk[1]!);
    final int count = int.parse(hunk[2] ?? '1');
    if (count > 0) {
      added.putIfAbsent(path, () => <int>{}).addAll(<int>[
        for (int n = first; n < first + count; n++) n,
      ]);
    }
  }
  return added;
}

typedef _Line = ({int raw, String text});
typedef _Position = ({String file, int index});

final RegExp _blockComment = RegExp(r'/\*.*?\*/', dotAll: true);

final RegExp _lineComment = RegExp(r'(^|[^:])//.*$');

final RegExp _directiveStart = RegExp(
  r'''^(?:(?:import|export|part)(?:\s+['"]|\s+of\b|$)|library(?:\s+[\w.]+)?\s*;)''',
);

final RegExp _space = RegExp(r'\s+');

/// ponytail: Comment markers inside a string literal are read as comments.
List<_Line> _normalise(String source) {
  final List<String> raw = source
      .replaceAllMapped(
        _blockComment,
        (Match m) => '\n' * '\n'.allMatches(m[0]!).length,
      )
      .split('\n');
  final List<_Line> lines = <_Line>[];
  bool inDirective = false;
  for (int i = 0; i < raw.length; i++) {
    final String code = raw[i]
        .replaceFirstMapped(_lineComment, (Match m) => m[1]!)
        .trim();
    if (code.isEmpty) {
      continue;
    }
    if (inDirective || _directiveStart.hasMatch(code)) {
      inDirective = !code.contains(';');
      continue;
    }
    lines.add((raw: i + 1, text: code.replaceAll(_space, '')));
  }
  return lines;
}

String _window(List<_Line> lines, int start, int length) =>
    <String>[for (int n = start; n < start + length; n++) lines[n].text]
        .join('\n');

Map<String, List<_Position>> _indexWindows(
  Map<String, List<_Line>> files,
  int minLines,
) {
  final Map<String, List<_Position>> index = <String, List<_Position>>{};
  for (final MapEntry<String, List<_Line>> f in files.entries) {
    for (int i = 0; i + minLines <= f.value.length; i++) {
      index.putIfAbsent(_window(f.value, i, minLines), () => <_Position>[]).add(
        (file: f.key, index: i),
      );
    }
  }
  return index;
}

final class _CloneScan {
  _CloneScan({required this.files, required this.added, required this.minLines})
    : index = _indexWindows(files, minLines);

  final Map<String, List<_Line>> files;
  final Map<String, Set<int>> added;
  final int minLines;
  final Map<String, List<_Position>> index;

  bool isAdded(String file, int i, int length) {
    final Set<int> numbers = added[file] ?? const <int>{};
    return files[file]!
        .getRange(i, i + length)
        .every((_Line l) => numbers.contains(l.raw));
  }

  _Position? matchAt(String file, int i) {
    if (!isAdded(file, i, minLines)) {
      return null;
    }
    return index[_window(files[file]!, i, minLines)]!
        .where((_Position p) => _isEligible(file, i, p))
        .firstOrNull;
  }

  bool _isEligible(String file, int i, _Position p) {
    if (p.file == file && (i - p.index).abs() < minLines) {
      return false;
    }
    final int order = p.file.compareTo(file);
    if (order != 0) {
      return order < 0 || !isAdded(p.file, p.index, minLines);
    }
    return p.index < i || !isAdded(p.file, p.index, minLines);
  }

  CloneBlock blockAt(String file, int i, _Position match) {
    final List<_Line> lines = files[file]!;
    final List<_Line> other = files[match.file]!;
    final int k = _blockLength(file, i, match);
    return CloneBlock(
      file: file,
      line: lines[i].raw,
      otherFile: match.file,
      otherLine: other[match.index].raw,
      lines: k,
      text: _window(lines, i, k),
    );
  }

  int _blockLength(String file, int i, _Position match) {
    int k = minLines;
    while (_extends(file, i, match, k)) {
      k++;
    }
    return k;
  }

  bool _extends(String file, int i, _Position match, int k) {
    final List<_Line> lines = files[file]!;
    final List<_Line> other = files[match.file]!;
    final int j = match.index;
    final bool inBounds = i + k < lines.length && j + k < other.length;
    if (!inBounds) {
      return false;
    }
    final bool sameText =
        isAdded(file, i + k, 1) && lines[i + k].text == other[j + k].text;
    return sameText && (match.file != file || k < (i - j).abs());
  }
}

List<CloneBlock> cloneBlocks({
  required Map<String, String> sources,
  required Map<String, Set<int>> added,
  required int minLines,
}) {
  final _CloneScan scan = _CloneScan(
    files: <String, List<_Line>>{
      for (final String path in sources.keys.toList()..sort())
        path: _normalise(sources[path]!),
    },
    added: added,
    minLines: minLines,
  );
  final Map<String, CloneBlock> blocks = <String, CloneBlock>{};
  for (final MapEntry<String, List<_Line>> f in scan.files.entries) {
    final String file = f.key;
    final List<_Line> lines = f.value;
    int i = 0;
    while (i + minLines <= lines.length) {
      final _Position? match = scan.matchAt(file, i);
      if (match == null) {
        i++;
        continue;
      }
      final CloneBlock block = scan.blockAt(file, i, match);
      blocks.putIfAbsent(block.id, () => block);
      i += block.lines;
    }
  }
  return blocks.values.toList();
}
