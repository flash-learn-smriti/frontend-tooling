import 'package:agentctl/src/orchestrator/gate_runner.dart';
import 'package:test/test.dart';

void main() {
  test('a verdict that differs only in what was cached is the same failure '
      '(A14)', () {
    GateOutcome verdict(List<String> cached) => GateOutcome(1, {
      'gate': 'chain-gate',
      'ok': false,
      'summary': 'failed: test',
      'cached': cached,
      'packages_run': 4 - cached.length,
    }, '');
    expect(
      verdict(const []).fingerprint,
      verdict(const ['packages/core']).fingerprint,
    );
  });
}
