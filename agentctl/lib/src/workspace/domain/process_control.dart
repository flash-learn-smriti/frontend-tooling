import 'package:fpdart/fpdart.dart';

import '../../core/failure.dart';

abstract interface class ProcessControl {
  Future<void> killGroup(
    int pid, {
    Duration grace = const Duration(seconds: 5),
  });

  bool isAlive(int pid);

  Future<bool> nestedUsernsBlocked();

  Future<Either<Failure, int>> userId();
}
