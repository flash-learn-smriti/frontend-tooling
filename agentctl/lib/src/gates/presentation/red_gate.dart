import 'package:yaml/yaml.dart';

import '../../core/dart_source.dart';
import '../../core/result.dart';
import '../../workspace/domain/virtual_display.dart';
import '../domain/flutter_tests.dart';
import '../domain/step_context.dart';

/// Red: the step's tests compile, every planned case exists and fails —
/// against stubs or a wrong value, not a missing symbol or a broken setup. A
/// case named in `passes_at_red:` may pass. With [fix] (a test corrected after
/// a dispute, implementation already in the tree) failing isn't required. A
/// `characterize` step is the reverse: every case passes ([redProblems]).
Future<GateResult> red(StepContext ctx, {bool fix = false}) async {
  final step = ctx.step;
  if (step.tdd == 'none') {
    return GateResult('red', ok: true, summary: 'tdd: none — no red phase');
  }

  final problems = <String>[];
  final missing = <String>[];
  final failing = <String>[];
  final passing = <String>[];
  final wrongReason = <Map<String, String>>[];
  final unclassified = <Map<String, String>>[];
  final details = <String, Object?>{};
  // A strict or behaviour step must fail every case it pins, and for the
  // reason the behaviour is missing; --fix and characterize judge neither.
  final judgeReason = !fix && step.tdd != 'characterize';
  final unexpected = <String>[];

  for (final MapEntry(key: dir, value: files) in ctx.testsByPackage().entries) {
    final TestRun run;
    try {
      run = await runFlutterTests(ctx.ws, dir, files);
    } on DisplayUnavailable catch (e) {
      return GateResult(
        'red',
        ok: false,
        summary: 'display unavailable: ${e.reason}',
        data: {
          'display_unavailable': [e.reason],
        },
      );
    }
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
          if (judgeReason && !step.passesAtRed.contains(c)) {
            unexpected.add('${spec.file}: "$c"');
          }
        } else {
          failing.add('${spec.file}: "$c"');
          if (judgeReason) {
            _classify(
              '${spec.file}: "$c"',
              hits.where((t) => !t.passed),
              wrongReason,
              unclassified,
            );
          }
        }
      }
    }
  }

  for (final g in step.goldens) {
    if (!ctx.ws.exists(g)) missing.add('$g (golden test missing)');
  }
  var stubs = 0;
  final libChanges = <String>[];
  // Since the step's base, so stubs a human committed after a halt count.
  for (final c in await ctx.changesSinceBase()) {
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
        passing: unexpected,
        wrongReason: wrongReason.length,
        libChanges: libChanges,
        stubsDeclared: step.stubsThrow,
        stubs: stubs,
      ),
    );
  }

  final goldenSetup = _goldenSetupProblems(ctx);
  problems.addAll(goldenSetup);

  return GateResult(
    'red',
    ok: problems.isEmpty,
    summary: problems.isEmpty
        ? '${failing.length} failing, ${passing.length} already passing — red is valid'
        : problems.join('; '),
    data: {
      'failing': failing.length,
      'already_passing': judgeReason ? unexpected : passing,
      'missing_cases': missing,
      'wrong_reason': wrongReason,
      'unclassified': unclassified,
      'lib_changes': libChanges,
      'stubs': stubs,
      'golden_setup': goldenSetup,
      if (step.tdd == 'characterize') 'characterize_failing': failing,
    },
    details: details,
  );
}

/// Sorts the failing [hits] of [name] into [wrongReason] (a setup error, with
/// its fix) or [unclassified] (an error no pattern knows). The first error
/// is the cause; later ones are what it left behind.
void _classify(
  String name,
  Iterable<TestOutcome> hits,
  List<Map<String, String>> wrongReason,
  List<Map<String, String>> unclassified,
) {
  final error =
      [
        for (final t in hits)
          if (t.errors.isNotEmpty) t.errors.first,
      ].firstOrNull ??
      '';
  final line = _headline(error);
  switch (failureKind(error)) {
    case FailureKind.harness:
      final cause = harnessError(error)!;
      wrongReason.add({
        'case': name,
        'kind': FailureKind.harness.name,
        'error': cause.line.trim(),
        'hint': cause.hint,
      });
    case FailureKind.unknown:
      unclassified.add({'case': name, 'error': line});
    case FailureKind.stub || FailureKind.assertion:
      break;
  }
}

/// The line of [error] that says what went wrong: past the framework's
/// banner and its "The following X was thrown" lead-in.
String _headline(String error) {
  final lines = [
    for (final l in error.split('\n'))
      if (l.trim().isNotEmpty && !l.startsWith('══')) l.trim(),
  ];
  if (lines.isEmpty) return '';
  final leadIn = lines.first.startsWith('The following ');
  return leadIn && lines.length > 1 ? lines[1] : lines.first;
}

/// A package whose step declares `goldens:` must tag them `golden` in its
/// `dart_test.yaml`: snap runs them with `--tags golden`, and the test-writer
/// is the one who may add the file.
List<String> _goldenSetupProblems(StepContext ctx) {
  final dirs = {
    for (final g in ctx.step.goldens)
      for (final d in ctx.packageDirs)
        if (g.startsWith('$d/')) d,
  };
  return [
    for (final dir in dirs)
      if (!_declaresGoldenTag(ctx, '$dir/dart_test.yaml'))
        '$dir/dart_test.yaml does not declare the golden tag',
  ];
}

bool _declaresGoldenTag(StepContext ctx, String file) {
  if (!ctx.ws.exists(file)) return false;
  try {
    final doc = loadYaml(ctx.ws.read(file));
    final tags = doc is YamlMap ? doc['tags'] : null;
    return tags is YamlMap && tags.containsKey('golden');
  } on YamlException {
    return false;
  }
}

/// What is wrong with a red run, given its findings; empty when red is valid.
/// [passing] holds the cases that pass without `passes_at_red:` leave, and
/// [wrongReason] counts the failures that are a broken setup.
/// Characterize steps pin existing behaviour, so their cases must all pass
/// and no lib file may change.
List<String> redProblems({
  required String tdd,
  required bool fix,
  required List<String> missing,
  required List<String> failing,
  List<String> passing = const [],
  int wrongReason = 0,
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
  if (!fix && passing.isNotEmpty) {
    problems.add(
      '${passing.length} planned case(s) pass before any implementation',
    );
  }
  if (!fix && wrongReason > 0) {
    problems.add(
      '$wrongReason case(s) fail on test setup, not on the behaviour',
    );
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
