import 'package:agentctl/src/gates/domain/flutter_tests.dart';

/// The failing tests of [now] that fail at the chain base too, by package
/// dir: the same name, in the same file below the package dir. A package
/// with no run in [atBase], or whose run there did not compile, has none.
Map<String, List<TestOutcome>> predatingFailures(
  Map<String, TestRun> now,
  Map<String, TestRun> atBase,
) {
  final result = <String, List<TestOutcome>>{};
  for (final MapEntry(key: dir, value: run) in now.entries) {
    final base = atBase[dir];
    if (base == null || !base.compiled) continue;
    final baseKeys = {
      for (final t in base.failing)
        '${t.name}\u0000${packageRelative(t.file, dir)}',
    };
    final predating = [
      for (final t in run.failing)
        if (baseKeys.contains('${t.name}\u0000${packageRelative(t.file, dir)}'))
          t,
    ];
    if (predating.isNotEmpty) result[dir] = predating;
  }
  return result;
}

/// [file] relative to the package [dir] it sits in; unchanged outside it.
String packageRelative(String file, String dir) {
  final marker = '/$dir/';
  final at = file.lastIndexOf(marker);
  return at < 0 ? file : file.substring(at + marker.length);
}
