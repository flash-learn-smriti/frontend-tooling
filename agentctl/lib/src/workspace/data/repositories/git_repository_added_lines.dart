part of 'git_repository.dart';

List<String> _addedDiffLines(String text, bool Function(String path) inScope) {
  final List<String> lines = <String>[];
  bool skip = false;
  for (final String line in text.split('\n')) {
    if (line.startsWith('+++ ')) {
      skip = _skipsDiffFile(line.substring(4), inScope);
      continue;
    }
    if (!skip && _isAddedContent(line)) {
      lines.add(line.substring(1));
    }
  }
  return lines;
}

bool _skipsDiffFile(String header, bool Function(String path) inScope) {
  final String path = header.replaceFirst(RegExp('^b/'), '');
  return isGenerated(path) || !inScope(path);
}

bool _isAddedContent(String line) =>
    line.startsWith('+') && !line.startsWith('+++');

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
