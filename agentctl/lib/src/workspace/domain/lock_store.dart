import 'package:fpdart/fpdart.dart';

import '../../core/failure.dart';
import 'entities/lock_record.dart';

abstract interface class HeldLock {
  String get path;
  void release();
}

abstract interface class LockStore {
  Either<Failure, HeldLock> acquire(String path, LockRecord record);
}
