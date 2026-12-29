import 'package:agentctl/src/core/dart_source.dart';
import 'package:agentctl/src/core/failure_bridge.dart';
import 'package:agentctl/src/workspace/domain/entities/git_entities.dart';
import 'package:agentctl/src/workspace/domain/repositories/git_repository_interface.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:path/path.dart' as p;

final RegExp _libDart = RegExp(r'^(packages|apps)/[^/]+/lib/.*\.dart$');
final RegExp _hunk = RegExp(r'^@@ -\d+(?:,\d+)? \+(\d+)(?:,(\d+))? @@');

bool _coverable(String path) => _libDart.hasMatch(path) && !isGenerated(path);

bool hasCode(String src) {
  final String code = stripComments(src)
      .replaceAll(RegExp(r"'([^'\\]|\\.)*'"), "''")
      .replaceAll(RegExp(r'"([^"\\]|\\.)*"'), '""')
      .replaceAll('\n', ' ');
  return RegExp(
    r'=>|\)\s*(async\*?|sync\*)?\s*\{|\sget\s+[A-Za-z_$][\w$]*\s*\{',
  ).hasMatch(code);
}

/// ponytail: Browser-only files (`dart:js_interop`, `package:web`) are skipped
/// by diff coverage and checked by hand in a browser, not measured.
bool webOnly(String src) => RegExp(
  r"""^\s*import\s+['"](dart:js_interop|package:web/)""",
  multiLine: true,
).hasMatch(stripComments(src));

Map<String, Set<int>> addedLineNumbers(String diff) {
  final Map<String, Set<int>> out = <String, Set<int>>{};
  String? file;
  for (final String line in diff.split('\n')) {
    if (line.startsWith('+++ ')) {
      final String path = line.substring(4).trim();
      file = path == '/dev/null' ? null : path.replaceFirst('b/', '');
      continue;
    }
    final RegExpMatch? m = _hunk.firstMatch(line);
    if (m == null || file == null) {
      continue;
    }
    final int start = int.parse(m[1]!);
    final int count = m[2] == null ? 1 : int.parse(m[2]!);
    final Set<int> set = out.putIfAbsent(file, () => <int>{});
    for (int i = 0; i < count; i++) {
      set.add(start + i);
    }
  }
  return out..removeWhere((_, Set<int> v) => v.isEmpty);
}

Map<String, Map<int, int>> parseLcov(String lcov) {
  final Map<String, Map<int, int>> out = <String, Map<int, int>>{};
  Map<int, int>? current;
  for (final String line in lcov.split('\n')) {
    if (line.startsWith('SF:')) {
      current = out.putIfAbsent(
        line.substring(3).trim().replaceAll(r'\', '/'),
        () => <int, int>{},
      );
    } else if (line.startsWith('end_of_record')) {
      current = null;
    } else if (current != null && line.startsWith('DA:')) {
      _recordDaLine(current, line.substring(3));
    }
  }
  return out;
}

void _recordDaLine(Map<int, int> current, String body) {
  final List<String> parts = body.split(',');
  final int? n = int.tryParse(parts[0]);
  if (n != null && parts.length > 1) {
    current[n] = int.tryParse(parts[1]) ?? 0;
  }
}

bool looksExecutable(String line) {
  final String t = line.trim();
  if (t.isEmpty) {
    return false;
  }
  if (RegExp(r'^(//|/\*|\*|@)').hasMatch(t)) {
    return false;
  }
  if (RegExp(r'^(import|export|part|library)\b').hasMatch(t)) {
    return false;
  }
  return !RegExp(r'^[{}()\[\];,]+$').hasMatch(t);
}

class DiffCoverage {
  DiffCoverage(this.hit, this.executable, this.uncovered, this.failures);

  final int hit;
  final int executable;

  final Map<String, List<int>> uncovered;

  final List<String> failures;

  int get percent => executable == 0 ? 100 : hit * 100 ~/ executable;

  bool meets(int threshold) => failures.isEmpty && percent >= threshold;
}

Future<Map<String, Set<int>>> changedLines(
  Workspace ws,
  GitRepositoryInterface git,
  String base,
) async {
  final Map<String, Set<int>> changed = addedLineNumbers(
    await git.out(<String>[
      'diff',
      '--no-renames',
      '--src-prefix=a/',
      '--dst-prefix=b/',
      '-U0',
      base,
      '--',
      'packages',
      'apps',
    ]).orThrow(),
  )..removeWhere((String path, _) => !_coverable(path) || !ws.exists(path));
  final List<Change> changes = await git.changesSince(base).orThrow();
  return _withWholeFiles(changed, _addedFileLines(ws, changes));
}

Map<String, int> _addedFileLines(Workspace ws, List<Change> changes) =>
    <String, int>{
      for (final Change c in changes)
        if (c.status == 'A' && _coverable(c.path) && ws.exists(c.path))
          c.path: ws.read(c.path).split('\n').length,
    };

Map<String, Set<int>> _withWholeFiles(
  Map<String, Set<int>> changed,
  Map<String, int> lineCounts,
) {
  for (final MapEntry<String, int> e in lineCounts.entries) {
    changed[e.key] = <int>{for (int i = 1; i <= e.value; i++) i};
  }
  return changed;
}

Set<String> touchedPackages(Map<String, Set<int>> changed) => <String>{
  for (final String f in changed.keys) Workspace.owningPackage(f)!,
};

class _CoverageTally {
  int hit = 0;
  int executable = 0;
  final Map<String, List<int>> uncovered = <String, List<int>>{};
  final List<String> failed = <String>[];

  void addMeasured(String file, Set<int> lines, Map<int, int> hits) {
    final List<int> missed = <int>[];
    for (final int n in lines) {
      final int? h = hits[n];
      if (h == null) {
        continue;
      }
      executable++;
      if (h > 0) {
        hit++;
      } else {
        missed.add(n);
      }
    }
    _recordMissed(file, missed);
  }

  void addUnmeasured(String file, List<int> missed) {
    executable += missed.length;
    _recordMissed(file, missed);
  }

  void _recordMissed(String file, List<int> missed) {
    if (missed.isNotEmpty) {
      uncovered[file] = missed..sort();
    }
  }
}

DiffCoverage coverageFromLcov(
  Workspace ws,
  Map<String, Set<int>> changed,
  Map<String, String> lcovByPackage, {
  Map<String, String> failures = const <String, String>{},
}) {
  final _CoverageTally tally = _CoverageTally();
  for (final MapEntry<String, List<String>>(
        key: String pkg,
        value: List<String> files,
      )
      in _filesByPackage(changed).entries) {
    final String? failure = failures[pkg];
    if (failure != null) {
      tally.failed.add('$pkg: tests failed\n$failure');
      continue;
    }
    final Map<String, Map<int, int>> lcov = parseLcov(lcovByPackage[pkg] ?? '');
    for (final String f in files) {
      final Map<int, int>? hits = _hitsFor(
        lcov,
        p.posix.relative(f, from: pkg),
      );
      if (hits == null) {
        tally.addUnmeasured(f, _unmeasuredMisses(ws, f, changed[f]!));
      } else {
        tally.addMeasured(f, changed[f]!, hits);
      }
    }
  }
  return DiffCoverage(
    tally.hit,
    tally.executable,
    tally.uncovered,
    tally.failed,
  );
}

Map<String, List<String>> _filesByPackage(Map<String, Set<int>> changed) {
  final Map<String, List<String>> byPackage = <String, List<String>>{};
  for (final String f in changed.keys.toList()..sort()) {
    byPackage.putIfAbsent(Workspace.owningPackage(f)!, () => <String>[]).add(f);
  }
  return byPackage;
}

Map<int, int>? _hitsFor(Map<String, Map<int, int>> lcov, String rel) => lcov
    .entries
    .where(
      (MapEntry<String, Map<int, int>> e) =>
          e.key == rel || e.key.endsWith('/$rel'),
    )
    .map((MapEntry<String, Map<int, int>> e) => e.value)
    .firstOrNull;

List<int> _unmeasuredMisses(Workspace ws, String f, Set<int> lines) {
  final String src = ws.read(f);
  if (!hasCode(src) || webOnly(src)) {
    return <int>[];
  }
  final List<String> text = src.split('\n');
  return <int>[
    for (final int n in lines)
      if (n <= text.length && looksExecutable(text[n - 1])) n,
  ];
}

String lineRanges(List<int> lines) {
  final List<String> parts = <String>[];
  for (int i = 0; i < lines.length; i++) {
    int j = i;
    while (j + 1 < lines.length && lines[j + 1] == lines[j] + 1) {
      j++;
    }
    parts.add(i == j ? '${lines[i]}' : '${lines[i]}-${lines[j]}');
    i = j;
  }
  return parts.join(', ');
}
