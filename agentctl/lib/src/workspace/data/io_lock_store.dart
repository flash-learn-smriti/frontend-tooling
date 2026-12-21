import 'dart:convert';
import 'dart:io';

import 'package:agentctl/src/core/failure.dart';
import 'package:agentctl/src/workspace/domain/entities/lock_record.dart';
import 'package:agentctl/src/workspace/domain/lock_store.dart';
import 'package:fpdart/fpdart.dart';
import 'package:injectable/injectable.dart';

@LazySingleton(as: LockStore)
class IoLockStore implements LockStore {
  const IoLockStore();

  @override
  Either<Failure, HeldLock> acquire(String path, LockRecord record) {
    File(path).parent.createSync(recursive: true);
    final RandomAccessFile raf = File(path).openSync(mode: FileMode.append);
    try {
      raf.lockSync();
    } on FileSystemException {
      raf.closeSync();
      return left(
        Failure.gate('another chain run holds $path (pid ${_holder(path)})'),
      );
    }
    raf
      ..truncateSync(0)
      // ponytail: An append-mode handle starts at the old end of the file, so
      // the write seeks to position `0` first.
      ..setPositionSync(0)
      ..writeStringSync(jsonEncode(record.toJson()))
      ..flushSync();
    return right(_HeldFile(path, raf));
  }

  Object _holder(String path) {
    try {
      final dynamic info = jsonDecode(File(path).readAsStringSync());
      return ((info as Map<String, Object?>)['pid']) ?? 'unknown';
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
