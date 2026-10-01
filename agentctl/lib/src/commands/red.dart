import '../dart_source.dart';
import '../flutter_tests.dart';
import '../result.dart';
import '../step_context.dart';

/// Red: the step's tests compile, every planned case exists, and at least one
/// fails — against stubs, not missing symbols. With [fix] (a test corrected
/// after a dispute, implementation already in the tree) failing isn't required.
/// A `characterize` step is the reverse: every case passes ([redProblems]).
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
        final hits = run.hits(spec.file, dir, c);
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
  var stubs = 0;
  final libChanges = <String>[];
  for (final c in await ctx.git.uncommitted()) {
    if (c.status == 'D' || c.isTest || !c.isDart || isGenerated(c.path)) {
      continue;
    }
    libChanges.add(c.path);
    stubs += stubCount(ctx.ws.read(c.path));
  }
  if (problems.isEmpty) {
    problems.addAll(
      redProblems(
        tdd: step.tdd,
        fix: fix,
        missing: missing,
        failing: failing,
        libChanges: libChanges,
        stubsDeclared: step.stubs.isNotEmpty,
        stubs: stubs,
      ),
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
      if (step.tdd == 'characterize') 'characterize_failing': failing,
    },
    details: details,
  );
}

/// What is wrong with a red run, given its findings; empty when red is valid.
/// Characterize steps pin existing behaviour, so their cases must all pass
/// and no lib file may change.
List<String> redProblems({
  required String tdd,
  required bool fix,
  required List<String> missing,
  required List<String> failing,
  required List<String> libChanges,
  required bool stubsDeclared,
  required int stubs,
}) {
  final problems = <String>[];
  if (missing.isNotEmpty) {
    problems.add('${missing.length} planned case(s) not found');
  }
  if (tdd == 'characterize') {
    if (failing.isNotEmpty) {
      problems.add(
        'characterize: ${failing.length} planned case(s) fail: '
        '${failing.join(', ')}',
      );
    }
    if (libChanges.isNotEmpty) {
      problems.add(
        'characterize: lib file(s) changed: ${libChanges.join(', ')}',
      );
    }
    return problems;
  }
  if (!fix && missing.isEmpty && failing.isEmpty) {
    problems.add('no planned case fails — nothing is pinned by these tests');
  }
  if (!fix && stubsDeclared && stubs == 0) {
    problems.add(
      "step declares stubs but no UnimplementedError('$stubMarker') was found",
    );
  }
  return problems;
}
