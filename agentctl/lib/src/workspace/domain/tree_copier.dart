import 'package:agentctl/src/core/failure.dart';
import 'package:fpdart/fpdart.dart';

abstract interface class TreeCopier {
  Future<bool> available();

  Future<Either<Failure, Unit>> copy(
    String root,
    List<String> relPaths,
    String to,
  );
}
