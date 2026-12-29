import 'package:path/path.dart' as p;
import 'package:ws_runner/src/testing/test_bundles.dart';
import 'package:ws_runner/src/workspace/workspace_member.dart';

const int _maxHints = 10;

final RegExp _bundledName = RegExp(
  r'^\S*\.ws_bundle_\d+\.dart: (test/\S*_test\.dart) ',
);
final RegExp _testPath = RegExp(r'(?:^|[\s/"])(test/\S*?_test\.dart)');
final RegExp _timePrefix = RegExp(r'^\d{2}:\d{2} *\+\d+ *(-\d+)?: *');

void writeFailedLogs(
  StringSink out,
  List<String> failed,
  Map<String, String> logs,
) {
  for (final String name in failed) {
    out
      ..writeln()
      ..writeln('---------------- output: $name ----------------')
      ..write(logs[name]!.endsWith('\n') ? logs[name] : '${logs[name]}\n');
  }
}

void writeFailureReport(
  StringSink out,
  String root,
  List<WorkspaceMember> failed,
  Map<String, String> logs,
  Map<String, BundlePlan> plans,
) {
  for (final WorkspaceMember m in failed) {
    _writePackageFailure(out, root, m, logs[m.name]!, plans[m.name]);
  }
}

void writeStaleDepsNote(StringSink out, Iterable<String> logs) {
  if (!logs.any(_needsDeps)) {
    return;
  }
  out
    ..writeln()
    ..writeln(
      "note: tests run with --no-pub; run 'just deps' if dependencies are stale",
    );
}

void _writePackageFailure(
  StringSink out,
  String root,
  WorkspaceMember m,
  String log,
  BundlePlan? plan,
) {
  out.writeln('${m.name}  (${m.dir})');
  final List<String> names = _failedTestNames(log, root, m);
  if (names.isEmpty) {
    out.writeln(
      '    (no test names — the package failed to build; see its output above)',
    );
  } else {
    for (final String n in names) {
      out.writeln('    $n');
    }
  }
  _printLines(out, _rerunLines(m, names, plan));
}

void _printLines(StringSink out, List<String> lines) {
  for (final String line in lines) {
    out.writeln(line);
  }
}

List<String> _failedTestNames(String log, String root, WorkspaceMember m) =>
    <String>{
      for (final String line in log.split('\n'))
        if (line.endsWith(' [E]')) _testName(line, root, m),
    }.toList()..sort();

String _testName(String line, String root, WorkspaceMember m) => line
    .replaceFirst(_timePrefix, '')
    .replaceAll('$root/', '')
    .replaceFirst(RegExp(r' \[E\]$'), '')
    .replaceFirstMapped(_bundledName, (Match b) => '${m.dir}/${b[1]}: ');

bool _needsDeps(String log) =>
    log.contains('No pubspec.lock') || log.contains('flutter pub get');

List<String> _rerunLines(
  WorkspaceMember m,
  List<String> names,
  BundlePlan? plan,
) {
  final String tool = m.isFlutter ? 'flutter' : 'dart';
  final Set<String> files = <String>{};
  final List<String> lines = <String>[];
  bool unattributed = false;
  for (final String n in names) {
    if (_isBundleLoadFailure(n)) {
      lines.addAll(_bundleFailureLines(n, plan));
      continue;
    }
    final String? file = _testPath.firstMatch(n)?.group(1);
    if (file == null) {
      unattributed = true;
    } else {
      files.add(file);
    }
  }
  final List<String> sorted = files.toList()..sort();
  for (final String f in sorted.take(_maxHints)) {
    lines.add('    re-run: cd ${m.dir} && $tool test $f');
  }
  if (sorted.length > _maxHints) {
    lines.add('    …and ${sorted.length - _maxHints} more');
  }
  if (sorted.isEmpty || unattributed) {
    lines.add('    re-run: cd ${m.dir} && $tool test');
  }
  return lines;
}

bool _isBundleLoadFailure(String name) =>
    name.startsWith('loading ') && name.contains('.ws_bundle_');

List<String> _bundleFailureLines(String name, BundlePlan? plan) {
  final String bundle = RegExp(r'\.ws_bundle_\d+\.dart')
      .firstMatch(name)!
      .group(0)!;
  final TestBundle? b = plan?.bundles
      .where((TestBundle b) => p.posix.basename(b.path) == bundle)
      .firstOrNull;
  final String culprit = b == null ? '' : ':';
  return <String>[
    '    bundle $bundle failed to compile; a member file is the culprit$culprit',
    for (final String f in b?.files ?? const <String>[]) '      $f',
  ];
}
