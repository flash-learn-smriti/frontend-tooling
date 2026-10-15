import 'dart:convert';
import 'dart:io';

import 'package:fpdart/fpdart.dart';
import 'package:injectable/injectable.dart';

import '../../core/failure.dart';
import '../domain/entities/lock_record.dart';
import '../domain/lock_store.dart';

@LazySingleton(as: LockStore)
class IoLockStore implements LockStore {
  const IoLockStore();

  @override
  Either<Failure, HeldLock> acquire(String path, LockRecord record) {
    File(path).parent.createSync(recursive: true);
    final raf = File(path).openSync(mode: FileMode.append);
    try {
      raf.lockSync(FileLock.exclusive);
    } on FileSystemException {
      raf.closeSync();
      return left(
        Failure.gate('another chain run holds $path (pid ${_holder(path)})'),
      );
    }
    raf
      ..truncateSync(0)
      // An append handle opened at the old end: write from the start.
      ..setPositionSync(0)
      ..writeStringSync(jsonEncode(record.toJson()))
      ..flushSync();
    return right(_HeldFile(path, raf));
  }

  Object _holder(String path) {
    try {
      final info = jsonDecode(File(path).readAsStringSync());
      return ((info as Map)['pid'] as Object?) ?? 'unknown';
    } on Object {
      return 'unknown';
    }
  }
}

class _HeldFile implements HeldLock {
  _HeldFile(this.path, this._raf);

  @override
  final String path;
  final RandomAccessFile _raf;

  @override
  void release() => _raf.closeSync();
}
