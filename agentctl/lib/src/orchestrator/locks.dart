import 'dart:convert';
import 'dart:io';

import '../result.dart';

/// An exclusive OS lock on a file, held until [release] or the process dies.
/// The OS drops it with the process, so a crash leaves no stale lock to clean
/// up. The file holds the holder's pid and start time for the error message.
///
/// fcntl locks belong to the process: another lock on the file inside it
/// succeeds, and closing *any* descriptor of the file frees the lock. So the
/// holder never reads its own lock file.
class RunLock {
  RunLock._(this.path, this._file);

  final String path;
  final RandomAccessFile _file;

  /// Takes the lock without waiting; [GateError] when another process holds it.
  static RunLock acquire(String path) {
    final file = File(path)..parent.createSync(recursive: true);
    final raf = file.openSync(mode: FileMode.append);
    try {
      raf.lockSync(FileLock.exclusive);
    } on FileSystemException {
      raf.closeSync();
      throw GateError('another chain run holds $path (pid ${_holder(path)})');
    }
    raf
      ..truncateSync(0)
      ..writeStringSync(
        jsonEncode({
          'pid': pid,
          'started': DateTime.now().toUtc().toIso8601String(),
        }),
      )
      ..flushSync();
    return RunLock._(path, raf);
  }

  /// Takes every lock in [paths] in order, or none: a failure releases the
  /// ones already held.
  static List<RunLock> acquireAll(List<String> paths) {
    final held = <RunLock>[];
    try {
      for (final path in paths) {
        held.add(acquire(path));
      }
    } on Object {
      for (final lock in held) {
        lock.release();
      }
      rethrow;
    }
    return held;
  }

  static String _holder(String path) {
    try {
      final info = jsonDecode(File(path).readAsStringSync());
      return '${(info as Map)['pid']}';
    } on Object {
      return 'unknown';
    }
  }

  void release() => _file.closeSync();
}
