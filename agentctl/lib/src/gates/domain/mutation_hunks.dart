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
  final List<MutationHunk> out = <MutationHunk>[];
  String? file;
  String? header;
  List<String> removed = <String>[];
  List<String> added = <String>[];
  bool inEnum = false;

  void flush() {
    final String? h = header;
    final String? f = file;
    if (h != null && f != null && !_pureData(removed, added, inEnum)) {
      out.add(MutationHunk(file: f, header: h, removed: removed, added: added));
    }
    header = null;
    removed = <String>[];
    added = <String>[];
    inEnum = false;
  }

  for (final String line in diff.split('\n')) {
    if (line.startsWith('diff --git ')) {
      flush();
      file = null;
    } else if (header == null && line.startsWith('+++ ')) {
      final String path = line.substring(4).trim();
      file = path.startsWith('b/') ? path.substring(2) : null;
      if (file != null && (!_libDart.hasMatch(file) || isGenerated(file))) {
        file = null;
      }
    } else if (line.startsWith('@@')) {
      flush();
      header = line;
    } else if (header == null) {
      continue;
    } else if (line.startsWith('-')) {
      removed.add(line.substring(1));
    } else if (line.startsWith('+')) {
      added.add(line.substring(1));
    } else if (_enumHead.hasMatch(line) || _enumHead.hasMatch(header!)) {
      inEnum = true;
    }
  }
  flush();
  return out;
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
