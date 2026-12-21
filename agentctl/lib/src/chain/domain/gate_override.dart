import 'package:agentctl/src/chain/domain/halt_memory.dart';
import 'package:agentctl/src/core/result.dart';

class GateOverride {
  GateOverride(this.key, String reason)
    : reason = reason.trim().replaceAll(RegExp(r'\s+'), ' ');

  final String key;

  final String reason;

  static final RegExp _allowed = RegExp(r'^\d+-\d+/(red|green|polish|check)$');

  String? problem(HaltRecord? halt) {
    if (reason.isEmpty) {
      return 'an override needs a reason: REASON="<text>"';
    }
    if (!_allowed.hasMatch(key)) {
      return 'cannot override "$key": an override names one step gate, '
          '<CC-SS>/red, /green, /polish or /check, never the chain gate or a '
          'snap';
    }
    if (halt == null) {
      return 'no halt on record for $key: an override replaces the gate of '
          'the unit a halt stopped at';
    }
    if (halt.key != key) {
      return 'the halt on record is about ${halt.key}, not $key';
    }
    if (!halt.overridable) {
      return 'the halt at ${halt.where} is not a gate verdict (${halt.reason}); '
          'an override replaces only a gate verdict';
    }
    return null;
  }

  void require(HaltRecord? halt) {
    final String? why = problem(halt);
    if (why != null) {
      throw GateError(why);
    }
  }
}
