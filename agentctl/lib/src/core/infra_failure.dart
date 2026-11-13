import 'package:agentctl/src/core/result.dart';

/// A network-shaped failure outlived its retry budget. A [GateError], so a
/// command with no halt report to write still ends on its message; a
/// [ChainRun] turns it into an infrastructure halt.
class InfraFailure extends GateError {
  InfraFailure(this.what, this.lastError)
    : super('$what: still failing after retries: $lastError');

  final String what;
  final Object lastError;
}
