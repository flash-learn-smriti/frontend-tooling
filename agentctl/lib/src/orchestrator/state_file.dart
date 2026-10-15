import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:agentctl/src/core/failure_bridge.dart';
import 'package:agentctl/src/workspace/data/io_file_store.dart';
import 'package:agentctl/src/workspace/data/system_clock.dart';
import 'package:agentctl/src/workspace/domain/clock.dart';
import 'package:agentctl/src/workspace/domain/file_store.dart';
import 'package:crypto/crypto.dart';

/// Writes [text] to [path] so a reader, or a kill mid-write, sees the old
/// content or the new one, never half of it.
void writeAtomic(
  String path,
  String text, {
  FileStore files = const IoFileStore(),
}) => files.writeAtomic(path, text).orThrow();

/// A fresh temp directory named from [prefix], returned as its path.
String createTempDir(String prefix, {FileStore files = const IoFileStore()}) =>
    files.createTemp(prefix).orThrow();

/// Deletes [path] and everything under it.
void deleteTree(String path, {FileStore files = const IoFileStore()}) =>
    files.delete(path, recursive: true).orThrow();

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
void appendLine(
  String path,
  String line, {
  FileStore files = const IoFileStore(),
}) => files.append(path, line).orThrow();

/// The JSON object at [path] as [parse] reads it; null when the file is
/// missing. A file that is not valid JSON or not shaped as [parse] expects is
/// renamed to `<path>.corrupt-<time>` for a human to look at, and read as
/// missing: a state file is machine-local convenience, never worth a crash.
T? readJson<T>(
  String path,
  T Function(Map<String, Object?>) parse, {
  void Function(String line)? log,
  FileStore files = const IoFileStore(),
  Clock clock = const SystemClock(),
}) {
  if (!files.exists(path)) return null;
  // An unreadable (e.g. not UTF-8) file is a Left: damaged like bad JSON.
  final text = files.read(path).fold((_) => null, (t) => t);
  try {
    if (text != null) {
      return parse(jsonDecode(text) as Map<String, Object?>);
    }
  } on FormatException {
    // Falls through to the quarantine.
  } on TypeError {
    // Falls through to the quarantine.
  }
  final stamp = clock.now().microsecondsSinceEpoch;
  var moved = '$path.corrupt-$stamp';
  for (var n = 2; files.exists(moved); n++) {
    moved = '$path.corrupt-$stamp-$n';
  }
  files.rename(path, moved).orThrow();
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
