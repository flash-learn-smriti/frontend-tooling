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
  final List<_FileBuilder> files = <_FileBuilder>[];
  _FileBuilder? file;
  bool inHunk = false;
  int hunk = -1;
  int oldLine = 0;
  int newLine = 0;
  for (final String line in diff.split('\n')) {
    final RegExpMatch? header = _fileHeader.firstMatch(line);
    if (header != null) {
      file = _FileBuilder(header.group(2)!);
      if (header.group(1) != header.group(2)) {
        file.oldPath = header.group(1);
      }
      files.add(file);
      inHunk = false;
      hunk = -1;
      continue;
    }
    if (file == null) {
      continue;
    }
    final RegExpMatch? at = _hunkHeader.firstMatch(line);
    if (at != null) {
      inHunk = true;
      hunk++;
      oldLine = int.parse(at.group(1)!);
      newLine = int.parse(at.group(2)!);
      continue;
    }
    if (!inHunk) {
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
      continue;
    }
    if (line.startsWith('+')) {
      file.added.add(
        ChangedLine(line: newLine++, text: line.substring(1), hunk: hunk),
      );
    } else if (line.startsWith('-')) {
      file.removed.add(
        ChangedLine(line: oldLine++, text: line.substring(1), hunk: hunk),
      );
    }
  }
  return <FileChange>[
    for (final _FileBuilder f in files)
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
