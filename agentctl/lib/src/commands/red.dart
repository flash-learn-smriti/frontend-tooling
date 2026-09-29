import '../dart_source.dart';
import '../flutter_tests.dart';
import '../result.dart';
import '../step_context.dart';

/// Red: the step's tests compile, every planned case exists, and at least one
/// fails — against stubs, not missing symbols. With [fix] (a test corrected
/// after a dispute, implementation already in the tree) failing isn't required.
Future<GateResult> red(StepContext ctx, {bool fix = false}) async {
  final step = ctx.step;
  if (step.tdd == 'none') {
    return GateResult('red', ok: true, summary: 'tdd: none — no red phase');
  }

  final problems = <String>[];
  final missing = <String>[];
  final failing = <String>[];
  final passing = <String>[];
  final details = <String, Object?>{};

  for (final MapEntry(key: dir, value: files) in ctx.testsByPackage().entries) {
    final run = await runFlutterTests(ctx.ws, dir, files);
    if (!run.compiled) {
      problems.add('$dir: tests do not compile');
      details['$dir.load_errors'] = run.loadErrors;
      details['$dir.output'] = run.rawTail;
      continue;
    }
    details['$dir.tests'] = [for (final t in run.tests) t.toJson()];
    for (final spec in step.tests.where((t) => t.file.startsWith('$dir/'))) {
      for (final c in spec.cases) {
        final hits = run.tests.where(
          (t) => t.matches(c) && spec.file.endsWith(_suffix(t.file, dir)),
        );
        if (hits.isEmpty) {
          missing.add('${spec.file}: "$c"');
        } else if (hits.every((t) => t.passed)) {
          passing.add('${spec.file}: "$c"');
        } else {
          failing.add('${spec.file}: "$c"');
        }
      }
    }
  }

  for (final g in step.goldens) {
    if (!ctx.ws.exists(g)) missing.add('$g (golden test missing)');
  }
  if (missing.isNotEmpty) {
    problems.add('${missing.length} planned case(s) not found');
  }
  if (!fix && problems.isEmpty && failing.isEmpty) {
    problems.add('no planned case fails — nothing is pinned by these tests');
  }

  var stubs = 0;
  final libChanges = <String>[];
  for (final c in await ctx.git.uncommitted()) {
    if (c.status == 'D' || c.isTest || !c.isDart || isGenerated(c.path)) {
      continue;
    }
    libChanges.add(c.path);
    stubs += stubCount(ctx.ws.read(c.path));
  }
  if (!fix && step.stubs.isNotEmpty && stubs == 0) {
    problems.add(
      "step declares stubs but no UnimplementedError('$stubMarker') was found",
    );
  }

  return GateResult(
    'red',
    ok: problems.isEmpty,
    summary: problems.isEmpty
        ? '${failing.length} failing, ${passing.length} already passing — red is valid'
        : problems.join('; '),
    data: {
      'failing': failing.length,
      'already_passing': passing,
      'missing_cases': missing,
      'lib_changes': libChanges,
      'stubs': stubs,
    },
    details: details,
  );
}

/// Package-relative form of a suite path the reporter printed.
String _suffix(String suitePath, String dir) {
  final normalized = suitePath.replaceAll(r'\', '/');
  final i = normalized.indexOf('$dir/');
  if (i >= 0) return normalized.substring(i);
  final t = normalized.indexOf('test/');
  return t >= 0 ? normalized.substring(t) : normalized;
}
