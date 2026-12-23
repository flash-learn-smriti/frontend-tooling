import 'package:agentctl/src/core/failure.dart';
import 'package:fpdart/fpdart.dart';

abstract interface class ProcessControl {
  Future<void> killGroup(
    int pid, {
    Duration grace = const Duration(seconds: 5),
  });

  bool isAlive(int pid);

  Future<bool> nestedUsernsBlocked();

  Future<Either<Failure, Option<int>>> userId();
}
