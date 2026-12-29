import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:agentctl/src/core/failure_bridge.dart';
import 'package:agentctl/src/workspace/domain/clock.dart';
import 'package:agentctl/src/workspace/domain/file_store.dart';
import 'package:crypto/crypto.dart';

void writeAtomic(String path, String text, {required FileStore files}) =>
    files.writeAtomic(path, text).orThrow();

String createTempDir(String prefix, {required FileStore files}) =>
    files.createTemp(prefix).orThrow();

void deleteTree(String path, {required FileStore files}) =>
    files.delete(path, recursive: true).orThrow();

String uuid() {
  final Random r = Random.secure();
  final List<int> b = List<int>.generate(16, (_) => r.nextInt(256));
  b[6] = (b[6] & 0x0f) | 0x40;
  b[8] = (b[8] & 0x3f) | 0x80;
  String hex(int from, int to) => b
      .sublist(from, to)
      .map((int x) => x.toRadixString(16).padLeft(2, '0'))
      .join();
  return '${hex(0, 4)}-${hex(4, 6)}-${hex(6, 8)}-${hex(8, 10)}-${hex(10, 16)}';
}

void appendLine(String path, String line, {required FileStore files}) =>
    files.append(path, line).orThrow();

T? readJson<T>(
  String path,
  T Function(Map<String, Object?>) parse, {
  required FileStore files,
  required Clock clock,
  void Function(String line)? log,
}) {
  if (!files.exists(path)) {
    return null;
  }
  final String? text = files.read(path).fold((_) => null, (String t) => t);
  final ({T value})? parsed = text == null ? null : _tryParse(text, parse);
  if (parsed != null) {
    return parsed.value;
  }
  _moveDamagedAside(path, files: files, clock: clock, log: log);
  return null;
}

({T value})? _tryParse<T>(String text, T Function(Map<String, Object?>) parse) {
  try {
    return (value: parse(jsonDecode(text) as Map<String, Object?>));
  } on FormatException {
    return null;
    // ignore: avoid_catching_errors
  } on TypeError catch (_) {
    return null;
  }
}

void _moveDamagedAside(
  String path, {
  required FileStore files,
  required Clock clock,
  void Function(String line)? log,
}) {
  final int stamp = clock.now().microsecondsSinceEpoch;
  String moved = '$path.corrupt-$stamp';
  for (int n = 2; files.exists(moved); n++) {
    moved = '$path.corrupt-$stamp-$n';
  }
  files.rename(path, moved).orThrow();
  log?.call('  (state file $path was damaged; moved to $moved)');
}

String sha256Of(Iterable<List<int>> parts) {
  final BytesBuilder bytes = BytesBuilder(copy: false);
  parts.forEach(bytes.add);
  return sha256.convert(bytes.takeBytes()).toString();
}

String sha256OfText(String text) => sha256Of(<List<int>>[utf8.encode(text)]);
