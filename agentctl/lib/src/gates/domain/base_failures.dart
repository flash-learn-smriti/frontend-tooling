import 'package:agentctl/src/gates/domain/flutter_tests.dart';

Map<String, List<TestOutcome>> predatingFailures(
  Map<String, TestRun> now,
  Map<String, TestRun> atBase,
) {
  final Map<String, List<TestOutcome>> result = <String, List<TestOutcome>>{};
  for (final MapEntry<String, TestRun>(key: String dir, value: TestRun run)
      in now.entries) {
    final TestRun? base = atBase[dir];
    if (base == null || !base.compiled) {
      continue;
    }
    final Set<String> baseKeys = <String>{
      for (final TestOutcome t in base.failing)
        '${t.name}\u0000${packageRelative(t.file, dir)}',
    };
    final List<TestOutcome> predating = <TestOutcome>[
      for (final TestOutcome t in run.failing)
        if (baseKeys.contains('${t.name}\u0000${packageRelative(t.file, dir)}'))
          t,
    ];
    if (predating.isNotEmpty) {
      result[dir] = predating;
    }
  }
  return result;
}

String packageRelative(String file, String dir) {
  final String marker = '/$dir/';
  final int at = file.lastIndexOf(marker);
  return at < 0 ? file : file.substring(at + marker.length);
}
