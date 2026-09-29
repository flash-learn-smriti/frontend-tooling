import 'dart:io';

import '../dart_source.dart';
import '../git.dart';
import '../result.dart';
import '../shell.dart';
import '../workspace.dart';

/// `(hit, found, seen)` for [target] in an lcov file's text.
({int hit, int found, bool seen}) lcovLines(String lcov, String target) {
  var hit = 0, found = 0, seen = false, on = false;
  for (final line in lcov.split('\n')) {
    if (line.startsWith('SF:')) {
      final sf = line.substring(3).trim().replaceAll(r'\', '/');
      on = sf == target || sf.endsWith('/$target');
      seen = seen || on;
    } else if (on && line.startsWith('DA:')) {
      final parts = line.substring(3).split(',');
      found++;
      if ((int.tryParse(parts[1]) ?? 0) > 0) hit++;
    }
  }
  return (hit: hit, found: found, seen: seen);
}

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

/// Line coverage of every non-generated lib file the chain's commits added or
/// changed, per owning package, against [threshold].
Future<GateResult> coverage(
  Workspace ws,
  String topic,
  String chain, {
  int threshold = 90,
}) async {
  final git = Git(ws);
  final n = int.tryParse(chain);
  if (n != null) chain = n.toString().padLeft(2, '0');
  final pattern = chain == 'all'
      ? r'\['
            '$topic'
            r' [0-9]{2}(-[0-9]{2}| review)\]'
      : r'\['
            '$topic $chain'
            r'(-[0-9]{2}| review)\]';
  final commits = await git.commitsMatching(pattern);
  if (commits.isEmpty) {
    throw GateError('no commits tagged for $topic chain $chain');
  }

  final files = <String>{};
  for (final sha in commits) {
    final names = await git.out([
      'show',
      '--pretty=format:',
      '--name-only',
      '--diff-filter=AM',
      sha,
    ]);
    for (final f in names.split('\n')) {
      if (RegExp(r'^(packages|apps)/[^/]+/lib/.*\.dart$').hasMatch(f) &&
          !isGenerated(f) &&
          ws.exists(f)) {
        files.add(f);
      }
    }
  }
  if (files.isEmpty) {
    return GateResult(
      'coverage',
      ok: true,
      summary: 'no coverable lib files changed',
    );
  }

  final byPackage = <String, List<String>>{};
  for (final f in files.toList()..sort()) {
    byPackage.putIfAbsent(Workspace.owningPackage(f)!, () => []).add(f);
  }

  final below = <String>[];
  final report = <String>[];
  final details = <String, Object?>{};
  for (final MapEntry(key: pkg, value: pkgFiles) in byPackage.entries) {
    final r = await ws.run('flutter', [
      'test',
      '--coverage',
      '--no-pub',
    ], cwd: pkg);
    if (!r.ok) {
      below.add('$pkg: tests failed');
      details['$pkg.output'] = tail(r.output);
      continue;
    }
    final lcovFile = File(ws.abs('$pkg/coverage/lcov.info'));
    final lcov = lcovFile.existsSync() ? lcovFile.readAsStringSync() : '';
    for (final f in pkgFiles) {
      final rel = f.substring(pkg.length + 1);
      final c = lcovLines(lcov, rel);
      final int pct;
      if (!c.seen) {
        pct = hasCode(ws.read(f)) ? 0 : 100;
      } else {
        pct = c.found == 0 ? 100 : c.hit * 100 ~/ c.found;
      }
      report.add('${pct.toString().padLeft(3)}%  (${c.hit}/${c.found})  $f');
      if (pct < threshold) below.add('$f $pct%');
    }
  }
  details['files'] = report;
  return GateResult(
    'coverage',
    ok: below.isEmpty,
    summary: below.isEmpty
        ? '${files.length} file(s) ≥ $threshold%'
        : '${below.length} file(s) below $threshold%',
    data: {'below': below},
    details: details,
  );
}
