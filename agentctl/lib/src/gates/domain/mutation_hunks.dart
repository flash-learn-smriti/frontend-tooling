import 'package:agentctl/src/core/dart_source.dart';

class MutationHunk {
  const MutationHunk({
    required this.file,
    required this.header,
    required this.removed,
    required this.added,
  });

  final String file;
  final String header;
  final List<String> removed;
  final List<String> added;
}

final RegExp _libDart = RegExp(r'^(packages|apps)/[^/]+/lib/.*\.dart$');
final RegExp _constLine = RegExp(r'^\s*(static\s+)?const\s');
final RegExp _enumValue = RegExp(r'^\s*\w+(\(.*\))?\s*[,;]?\s*$');
final RegExp _enumHead = RegExp(r'\benum\s+\w+');

List<MutationHunk> mutationHunks(String diff) {
  final _HunkScan scan = _HunkScan();
  for (final String line in diff.split('\n')) {
    scan.feed(line);
  }
  scan.flush();
  return scan.out;
}

class _HunkScan {
  final List<MutationHunk> out = <MutationHunk>[];

  String? _file;
  String? _header;
  List<String> _removed = <String>[];
  List<String> _added = <String>[];
  bool _inEnum = false;

  void feed(String line) {
    if (line.startsWith('diff --git ')) {
      flush();
      _file = null;
    } else if (_header == null && line.startsWith('+++ ')) {
      _file = _sourcePath(line.substring(4).trim());
    } else if (line.startsWith('@@')) {
      flush();
      _header = line;
    } else if (_header == null) {
      return;
    } else if (line.startsWith('-')) {
      _removed.add(line.substring(1));
    } else if (line.startsWith('+')) {
      _added.add(line.substring(1));
    } else if (_enumHead.hasMatch(line) || _enumHead.hasMatch(_header!)) {
      _inEnum = true;
    }
  }

  void flush() {
    final String? header = _header;
    final String? file = _file;
    if (header != null &&
        file != null &&
        !_pureData(_removed, _added, _inEnum)) {
      out.add(
        MutationHunk(
          file: file,
          header: header,
          removed: _removed,
          added: _added,
        ),
      );
    }
    _header = null;
    _removed = <String>[];
    _added = <String>[];
    _inEnum = false;
  }
}

String? _sourcePath(String path) {
  if (!path.startsWith('b/')) {
    return null;
  }
  final String file = path.substring(2);
  return _libDart.hasMatch(file) && !isGenerated(file) ? file : null;
}

bool _pureData(List<String> removed, List<String> added, bool inEnum) {
  final List<String> changed = <String>[...removed, ...added];
  if (changed.isEmpty) {
    return false;
  }
  return changed.every(
    (String l) => _constLine.hasMatch(l) || (inEnum && _enumValue.hasMatch(l)),
  );
}
