import 'package:agentctl/src/core/failure.dart';
import 'package:agentctl/src/workspace/domain/entities/lock_record.dart';
import 'package:fpdart/fpdart.dart';

abstract interface class HeldLock {
  String get path;
  void release();
}

abstract interface class LockStore {
  Either<Failure, HeldLock> acquire(String path, LockRecord record);
}
