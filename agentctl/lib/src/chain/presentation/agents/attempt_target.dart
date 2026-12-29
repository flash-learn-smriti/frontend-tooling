import 'package:agentctl/src/agents/domain/roles.dart';
import 'package:agentctl/src/gates/domain/gates.dart';

/// The run key, rung, attempt number, gate, step and failure history that one ladder attempt works against.
class AttemptTarget {
  const AttemptTarget({
    required this.key,
    required this.rung,
    required this.attempt,
    required this.gate,
    required this.step,
    required this.failures,
  });

  final String key;
  final Rung rung;
  final int attempt;
  final List<String> gate;
  final String step;
  final List<GateOutcome> failures;
}
