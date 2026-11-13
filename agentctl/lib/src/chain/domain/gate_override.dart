import 'package:agentctl/src/core/result.dart';

import 'halt_memory.dart';

/// A human's replacement of one gate's verdict, for the gate that is wrong
/// while the work is right (W65). It names the halted unit and says why, and
/// it is spent by the next run of that unit's gate: never reusable, never
/// carried to another unit.
class GateOverride {
  GateOverride(this.key, String reason)
    : reason = reason.trim().replaceAll(RegExp(r'\s+'), ' ');

  /// The halted unit: `<CC-SS>/red|green|polish|check`.
  final String key;

  /// One line, as it is written into the commit trailer and the PR.
  final String reason;

  /// The step gates an override may replace. Never the chain gate or snap:
  /// those answer for the whole chain and for pixels only a human judges.
  static final _allowed = RegExp(r'^\d+-\d+/(red|green|polish|check)$');

  /// What is wrong with asking for this override over [halt] (the chain's
  /// halt record, if any); null when it is allowed.
  String? problem(HaltRecord? halt) {
    if (reason.isEmpty) return 'an override needs a reason: REASON="<text>"';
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

  /// Throws a [GateError] naming [problem].
  void require(HaltRecord? halt) {
    final why = problem(halt);
    if (why != null) throw GateError(why);
  }
}
