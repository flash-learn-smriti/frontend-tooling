part of 'git_repository.dart';

final RegExp _hunkHeader = RegExp(r'^@@ -\d+(?:,(\d+))? \+\d+(?:,(\d+))? @@');

List<String> _addedDiffLines(String text, bool Function(String path) inScope) {
  final List<String> lines = <String>[];
  bool skip = false;
  final _HunkBudget budget = _HunkBudget();
  for (final String line in text.split('\n')) {
    if (budget.inHunk) {
      final String? added = budget.take(line);
      if (added != null && !skip) {
        lines.add(added);
      }
      continue;
    }
    if (line.startsWith('+++ ')) {
      skip = _skipsDiffFile(line.substring(4), inScope);
      continue;
    }
    final RegExpMatch? hunk = _hunkHeader.firstMatch(line);
    if (hunk != null) {
      budget.start(hunk);
    }
  }
  return lines;
}

class _HunkBudget {
  int _oldLeft = 0;
  int _newLeft = 0;

  bool get inHunk => _oldLeft > 0 || _newLeft > 0;

  void start(RegExpMatch header) {
    _oldLeft = _hunkLength(header[1]);
    _newLeft = _hunkLength(header[2]);
  }

  String? take(String line) {
    if (line.startsWith('+')) {
      _newLeft--;
      return line.substring(1);
    }
    if (line.startsWith('-')) {
      _oldLeft--;
    } else if (line.startsWith(' ')) {
      _oldLeft--;
      _newLeft--;
    }
    return null;
  }
}

int _hunkLength(String? count) => count == null ? 1 : int.parse(count);

bool _skipsDiffFile(String header, bool Function(String path) inScope) {
  final String path = header.replaceFirst(RegExp('^b/'), '');
  return isGenerated(path) || !inScope(path);
}

List<String> _untrackedLines(
  Workspace ws,
  List<Change> files,
  bool Function(String path) inScope,
) {
  final List<String> lines = <String>[];
  for (final Change change in files) {
    if (_skipsUntracked(ws, change.path, inScope)) {
      continue;
    }
    final String text = ws.read(change.path);
    lines.addAll(
      (text.endsWith('\n') ? text.substring(0, text.length - 1) : text).split(
        '\n',
      ),
    );
  }
  return lines;
}

bool _skipsUntracked(
  Workspace ws,
  String path,
  bool Function(String path) inScope,
) =>
    isGateIgnored(path) ||
    isGenerated(path) ||
    !inScope(path) ||
    !ws.exists(path);
