import 'package:agentctl/src/core/result.dart';

class InfraFailure extends GateError {
  InfraFailure(this.what, this.lastError)
    : super('$what: still failing after retries: $lastError');

  final String what;
  final Object lastError;
}
