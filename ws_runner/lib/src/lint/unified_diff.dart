import 'package:ws_runner/src/lint/change_set.dart';

final RegExp _fileHeader = RegExp(r'^diff --git a/(.*) b/(.*)$');
final RegExp _hunkHeader = RegExp(r'^@@ -(\d+)(?:,\d+)? \+(\d+)(?:,\d+)? @@');

class _FileBuilder {
  _FileBuilder(this.path);

  String path;
  String? oldPath;
  bool deleted = false;
  bool created = false;
  bool binary = false;
  final List<ChangedLine> removed = <ChangedLine>[];
  final List<ChangedLine> added = <ChangedLine>[];
}

/// Parses `git diff -M --no-color --unified=0` output. [baseSource] supplies
/// the base text of a file by its base path; a created file never asks.
List<FileChange> parseUnifiedDiff(
  String diff, {
  String? Function(String path)? baseSource,
}) {
  final _DiffParser parser = _DiffParser();
  for (final String line in diff.split('\n')) {
    parser.consume(line);
  }
  return <FileChange>[
    for (final _FileBuilder f in parser.files)
      FileChange(
        path: f.path,
        oldPath: f.oldPath,
        removed: f.removed,
        added: f.added,
        deleted: f.deleted,
        created: f.created,
        binary: f.binary,
        baseSource: f.created || f.binary || baseSource == null
            ? null
            : baseSource(f.oldPath ?? f.path),
      ),
  ];
}

class _DiffParser {
  final List<_FileBuilder> files = <_FileBuilder>[];
  _FileBuilder? _file;
  bool _inHunk = false;
  int _hunk = -1;
  int _oldLine = 0;
  int _newLine = 0;

  void consume(String line) {
    if (_startFile(line)) {
      return;
    }
    final _FileBuilder? file = _file;
    if (file == null || _startHunk(line)) {
      return;
    }
    if (_inHunk) {
      _readHunkLine(file, line);
    } else {
      _readMetaLine(file, line);
    }
  }

  bool _startFile(String line) {
    final RegExpMatch? header = _fileHeader.firstMatch(line);
    if (header == null) {
      return false;
    }
    final _FileBuilder file = _FileBuilder(header.group(2)!);
    if (header.group(1) != header.group(2)) {
      file.oldPath = header.group(1);
    }
    files.add(file);
    _file = file;
    _inHunk = false;
    _hunk = -1;
    return true;
  }

  bool _startHunk(String line) {
    final RegExpMatch? at = _hunkHeader.firstMatch(line);
    if (at == null) {
      return false;
    }
    _inHunk = true;
    _hunk++;
    _oldLine = int.parse(at.group(1)!);
    _newLine = int.parse(at.group(2)!);
    return true;
  }

  void _readMetaLine(_FileBuilder file, String line) {
    if (line.startsWith('new file mode')) {
      file.created = true;
    } else if (line.startsWith('deleted file mode')) {
      file.deleted = true;
    } else if (line.startsWith('Binary files ')) {
      file.binary = true;
    } else if (line.startsWith('rename from ')) {
      file.oldPath = line.substring('rename from '.length);
    } else if (line.startsWith('rename to ')) {
      file.path = line.substring('rename to '.length);
    }
  }

  void _readHunkLine(_FileBuilder file, String line) {
    if (line.startsWith('+')) {
      file.added.add(
        ChangedLine(line: _newLine++, text: line.substring(1), hunk: _hunk),
      );
    } else if (line.startsWith('-')) {
      file.removed.add(
        ChangedLine(line: _oldLine++, text: line.substring(1), hunk: _hunk),
      );
    }
  }
}
