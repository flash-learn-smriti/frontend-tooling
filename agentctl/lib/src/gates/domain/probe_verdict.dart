import 'package:agentctl/src/gates/domain/flutter_tests.dart';

Map<String, String>? probeWrongReason(String name, Iterable<TestOutcome> hits) {
  for (final TestOutcome t in hits) {
    if (!isTestSideCase(t)) {
      continue;
    }
    final ({String hint, String line})? cause = harnessError(t.errors.first);
    if (cause == null) {
      continue;
    }
    return <String, String>{
      'case': name,
      'kind': FailureKind.harness.name,
      'error': cause.line.trim(),
      'hint': cause.hint,
    };
  }
  return null;
}
