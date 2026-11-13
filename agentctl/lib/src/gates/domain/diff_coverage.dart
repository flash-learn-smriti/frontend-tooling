import 'package:path/path.dart' as p;

import '../../core/dart_source.dart';
import '../../core/failure_bridge.dart';
import '../../workspace/domain/repositories/git_repository_interface.dart';
import '../../workspace/domain/workspace.dart';

final _libDart = RegExp(r'^(packages|apps)/[^/]+/lib/.*\.dart$');
final _hunk = RegExp(r'^@@ -\d+(?:,\d+)? \+(\d+)(?:,(\d+))? @@');

bool _coverable(String path) => _libDart.hasMatch(path) && !isGenerated(path);

/// True when a Dart file holds executable code (after dropping comments and
/// string contents): an `=>`, a function body, or a getter body.
bool hasCode(String src) {
  final code = stripComments(src)
      .replaceAll(RegExp(r"'([^'\\]|\\.)*'"), "''")
      .replaceAll(RegExp(r'"([^"\\]|\\.)*"'), '""')
      .replaceAll('\n', ' ');
  return RegExp(
    r'=>|\)\s*(async\*?|sync\*)?\s*\{|\sget\s+[A-Za-z_$][\w$]*\s*\{',
  ).hasMatch(code);
}

/// True when a Dart file imports a browser-only library (`dart:js_interop`,
/// `package:web`): the VM test run can never load it, so diff coverage skips
/// it. ponytail: such files are checked by hand in a browser, not measured.
bool webOnly(String src) => RegExp(
  r"""^\s*import\s+['"](dart:js_interop|package:web/)""",
  multiLine: true,
).hasMatch(stripComments(src));

/// Line numbers of [diff] (`git diff -U0`) that exist after the change, per
/// new-side path.
Map<String, Set<int>> addedLineNumbers(String diff) {
  final out = <String, Set<int>>{};
  String? file;
  for (final line in diff.split('\n')) {
    if (line.startsWith('+++ ')) {
      final path = line.substring(4).trim();
      file = path == '/dev/null' ? null : path.replaceFirst('b/', '');
      continue;
    }
    final m = _hunk.firstMatch(line);
    if (m == null || file == null) continue;
    final start = int.parse(m[1]!);
    final count = m[2] == null ? 1 : int.parse(m[2]!);
    final set = out.putIfAbsent(file, () => {});
    for (var i = 0; i < count; i++) {
      set.add(start + i);
    }
  }
  return out..removeWhere((_, v) => v.isEmpty);
}

/// Executable-line hit counts per source file in an lcov report.
Map<String, Map<int, int>> parseLcov(String lcov) {
  final out = <String, Map<int, int>>{};
  Map<int, int>? current;
  for (final line in lcov.split('\n')) {
    if (line.startsWith('SF:')) {
      current = out.putIfAbsent(
        line.substring(3).trim().replaceAll(r'\', '/'),
        () => {},
      );
    } else if (current != null && line.startsWith('DA:')) {
      final parts = line.substring(3).split(',');
      final n = int.tryParse(parts[0]);
      if (n != null) current[n] = int.tryParse(parts[1]) ?? 0;
    } else if (line.startsWith('end_of_record')) {
      current = null;
    }
  }
  return out;
}

/// A line that would count as executable if a test loaded its file: not
/// blank, a comment, a directive or a lone bracket.
bool looksExecutable(String line) {
  final t = line.trim();
  if (t.isEmpty) return false;
  if (RegExp(r'^(//|/\*|\*|@)').hasMatch(t)) return false;
  if (RegExp(r'^(import|export|part|library)\b').hasMatch(t)) return false;
  return !RegExp(r'^[{}()\[\];,]+$').hasMatch(t);
}

class DiffCoverage {
  DiffCoverage(this.hit, this.executable, this.uncovered, this.failures);

  final int hit;
  final int executable;

  /// Uncovered changed lines per file.
  final Map<String, List<int>> uncovered;

  /// Packages whose coverage run failed.
  final List<String> failures;

  int get percent => executable == 0 ? 100 : hit * 100 ~/ executable;

  bool meets(int threshold) => failures.isEmpty && percent >= threshold;
}

/// The non-generated `lib/` lines changed since [base] (working tree and
/// untracked files included), per file.
Future<Map<String, Set<int>>> changedLines(
  Workspace ws,
  GitRepositoryInterface git,
  String base,
) async {
  final changed = addedLineNumbers(
    await git.out([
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
  )..removeWhere((path, _) => !_coverable(path) || !ws.exists(path));
  for (final c in await git.changesSince(base).orThrow()) {
    if (c.status == 'A' && _coverable(c.path) && ws.exists(c.path)) {
      final lines = ws.read(c.path).split('\n').length;
      changed[c.path] = {for (var i = 1; i <= lines; i++) i};
    }
  }
  return changed;
}

/// The package directories owning the files of [changed].
Set<String> touchedPackages(Map<String, Set<int>> changed) => {
  for (final f in changed.keys) Workspace.owningPackage(f)!,
};

/// Coverage of the [changed] lines from each package's `lcov.info`
/// ([lcovByPackage], package dir → its text; a touched package without one
/// had no test load its files). A package in [failures] (dir → what its run
/// said) ran no usable coverage: it fails the check and is not measured.
DiffCoverage coverageFromLcov(
  Workspace ws,
  Map<String, Set<int>> changed,
  Map<String, String> lcovByPackage, {
  Map<String, String> failures = const {},
}) {
  final byPackage = <String, List<String>>{};
  for (final f in changed.keys.toList()..sort()) {
    byPackage.putIfAbsent(Workspace.owningPackage(f)!, () => []).add(f);
  }

  var hit = 0, executable = 0;
  final uncovered = <String, List<int>>{};
  final failed = <String>[];
  for (final MapEntry(key: pkg, value: files) in byPackage.entries) {
    final failure = failures[pkg];
    if (failure != null) {
      failed.add('$pkg: tests failed\n$failure');
      continue;
    }
    final lcov = parseLcov(lcovByPackage[pkg] ?? '');
    for (final f in files) {
      final rel = p.posix.relative(f, from: pkg);
      final hits = lcov.entries
          .where((e) => e.key == rel || e.key.endsWith('/$rel'))
          .map((e) => e.value)
          .firstOrNull;
      final lines = changed[f]!;
      final missed = <int>[];
      if (hits == null) {
        // No test loaded the file: every changed line of code is uncovered,
        // unless only a browser could load it.
        final src = ws.read(f);
        if (!hasCode(src) || webOnly(src)) continue;
        final text = src.split('\n');
        for (final n in lines) {
          if (n <= text.length && looksExecutable(text[n - 1])) missed.add(n);
        }
        executable += missed.length;
      } else {
        for (final n in lines) {
          final h = hits[n];
          if (h == null) continue;
          executable++;
          if (h > 0) {
            hit++;
          } else {
            missed.add(n);
          }
        }
      }
      if (missed.isNotEmpty) uncovered[f] = missed..sort();
    }
  }
  return DiffCoverage(hit, executable, uncovered, failed);
}

/// `12-15, 20` for `[12, 13, 14, 15, 20]`.
String lineRanges(List<int> lines) {
  final parts = <String>[];
  for (var i = 0; i < lines.length; i++) {
    var j = i;
    while (j + 1 < lines.length && lines[j + 1] == lines[j] + 1) {
      j++;
    }
    parts.add(i == j ? '${lines[i]}' : '${lines[i]}-${lines[j]}');
    i = j;
  }
  return parts.join(', ');
}
