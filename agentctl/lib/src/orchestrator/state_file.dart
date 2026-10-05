import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

/// Writes [text] to [path] so a reader, or a kill mid-write, sees the old
/// content or the new one, never half of it.
void writeAtomic(String path, String text) {
  final tmp = File('$path.tmp')..parent.createSync(recursive: true);
  tmp.writeAsStringSync(text, flush: true);
  tmp.renameSync(path);
}

/// A random version-4 UUID: a session or launch id.
String uuid() {
  final r = Random.secure();
  final b = List<int>.generate(16, (_) => r.nextInt(256));
  b[6] = (b[6] & 0x0f) | 0x40;
  b[8] = (b[8] & 0x3f) | 0x80;
  String hex(int from, int to) => b
      .sublist(from, to)
      .map((x) => x.toRadixString(16).padLeft(2, '0'))
      .join();
  return '${hex(0, 4)}-${hex(4, 6)}-${hex(6, 8)}-${hex(8, 10)}-${hex(10, 16)}';
}

/// Appends one [line] to [path], flushed: damage stays within that line.
void appendLine(String path, String line) {
  (File(path)..parent.createSync(recursive: true)).writeAsStringSync(
    '$line\n',
    mode: FileMode.append,
    flush: true,
  );
}

/// The JSON object at [path] as [parse] reads it; null when the file is
/// missing. A file that is not valid JSON or not shaped as [parse] expects is
/// renamed to `<path>.corrupt-<time>` for a human to look at, and read as
/// missing: a state file is machine-local convenience, never worth a crash.
T? readJson<T>(
  String path,
  T Function(Map<String, Object?>) parse, {
  void Function(String line)? log,
}) {
  final file = File(path);
  if (!file.existsSync()) return null;
  try {
    return parse(jsonDecode(file.readAsStringSync()) as Map<String, Object?>);
  } on FormatException {
    // Falls through to the quarantine.
  } on TypeError {
    // Falls through to the quarantine.
  }
  final stamp = DateTime.now().microsecondsSinceEpoch;
  var moved = '$path.corrupt-$stamp';
  for (var n = 2; File(moved).existsSync(); n++) {
    moved = '$path.corrupt-$stamp-$n';
  }
  file.renameSync(moved);
  log?.call('  (state file $path was damaged; moved to $moved)');
  return null;
}

/// SHA-256 of [parts] in order, as hex.
String sha256Of(Iterable<List<int>> parts) {
  final bytes = BytesBuilder(copy: false);
  parts.forEach(bytes.add);
  return sha256.convert(bytes.takeBytes()).toString();
}

/// [sha256Of] over one string.
String sha256OfText(String text) => sha256Of([utf8.encode(text)]);
