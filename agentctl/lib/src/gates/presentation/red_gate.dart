import 'package:agentctl/src/core/dart_source.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/gates/domain/flutter_tests.dart';
import 'package:agentctl/src/gates/domain/step_context.dart';
import 'package:agentctl/src/plan/domain/entities/step.dart';
import 'package:agentctl/src/workspace/domain/entities/git_entities.dart';
import 'package:agentctl/src/workspace/domain/virtual_display.dart';
import 'package:yaml/yaml.dart';

Future<GateResult> red(StepContext ctx, {bool fix = false}) async {
  final Step step = ctx.step;
  if (step.tdd == 'none') {
    return GateResult('red', ok: true, summary: 'tdd: none — no red phase');
  }

  final List<String> problems = <String>[];
  final List<String> missing = <String>[];
  final List<String> failing = <String>[];
  final List<String> passing = <String>[];
  final List<Map<String, String>> wrongReason = <Map<String, String>>[];
  final List<Map<String, String>> unclassified = <Map<String, String>>[];
  final Map<String, Object?> details = <String, Object?>{};
  final bool judgeReason = !fix && step.tdd != 'characterize';
  final List<String> unexpected = <String>[];

  for (final MapEntry<String, List<String>>(
        key: String dir,
        value: List<String> files,
      )
      in ctx.testsByPackage().entries) {
    final TestRun run;
    try {
      run = await runFlutterTests(ctx.ws, dir, files);
    } on DisplayUnavailable catch (e) {
      return GateResult(
        'red',
        ok: false,
        summary: 'display unavailable: ${e.reason}',
        data: <String, Object?>{
          'display_unavailable': <String>[e.reason],
        },
      );
    }
    if (!run.compiled) {
      problems.add('$dir: tests do not compile');
      details['$dir.load_errors'] = run.loadErrors;
      details['$dir.output'] = run.rawTail;
      continue;
    }
    details['$dir.tests'] = <Map<String, Object?>>[
      for (final TestOutcome t in run.tests) t.toJson(),
    ];
    for (final TestSpec spec in step.tests.where(
      (TestSpec t) => t.file.startsWith('$dir/'),
    )) {
      for (final String c in spec.cases) {
        final Iterable<TestOutcome> hits = run.hits(spec.file, dir, c);
        if (hits.isEmpty) {
          missing.add('${spec.file}: "$c"');
        } else if (hits.every((TestOutcome t) => t.passed)) {
          passing.add('${spec.file}: "$c"');
          if (judgeReason && !step.passesAtRed.contains(c)) {
            unexpected.add('${spec.file}: "$c"');
          }
        } else {
          failing.add('${spec.file}: "$c"');
          if (judgeReason) {
            _classify(
              '${spec.file}: "$c"',
              hits.where((TestOutcome t) => !t.passed),
              wrongReason,
              unclassified,
            );
          }
        }
      }
    }
  }

  for (final String g in step.goldens) {
    if (!ctx.ws.exists(g)) {
      missing.add('$g (golden test missing)');
    }
  }
  int stubs = 0;
  final List<String> libChanges = <String>[];
  for (final Change c in await ctx.changesSinceBase()) {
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

  final List<String> goldenSetup = _goldenSetupProblems(ctx);
  problems.addAll(goldenSetup);

  return GateResult(
    'red',
    ok: problems.isEmpty,
    summary: problems.isEmpty
        ? '${failing.length} failing, ${passing.length} already passing — red is valid'
        : problems.join('; '),
    data: <String, Object?>{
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

void _classify(
  String name,
  Iterable<TestOutcome> hits,
  List<Map<String, String>> wrongReason,
  List<Map<String, String>> unclassified,
) {
  final String error =
      <String>[
        for (final TestOutcome t in hits)
          if (t.errors.isNotEmpty) t.errors.first,
      ].firstOrNull ??
      '';
  final String line = _headline(error);
  switch (failureKind(error)) {
    case FailureKind.harness:
      final ({String hint, String line}) cause = harnessError(error)!;
      wrongReason.add(<String, String>{
        'case': name,
        'kind': FailureKind.harness.name,
        'error': cause.line.trim(),
        'hint': cause.hint,
      });
    case FailureKind.unknown:
      unclassified.add(<String, String>{'case': name, 'error': line});
    case FailureKind.stub || FailureKind.assertion:
      break;
  }
}

String _headline(String error) {
  final List<String> lines = <String>[
    for (final String l in error.split('\n'))
      if (l.trim().isNotEmpty && !l.startsWith('══')) l.trim(),
  ];
  if (lines.isEmpty) {
    return '';
  }
  final bool leadIn = lines.first.startsWith('The following ');
  return leadIn && lines.length > 1 ? lines[1] : lines.first;
}

List<String> _goldenSetupProblems(StepContext ctx) {
  final Set<String> dirs = <String>{
    for (final String g in ctx.step.goldens)
      for (final String d in ctx.packageDirs)
        if (g.startsWith('$d/')) d,
  };
  return <String>[
    for (final String dir in dirs)
      if (!_declaresGoldenTag(ctx, '$dir/dart_test.yaml'))
        '$dir/dart_test.yaml does not declare the golden tag',
  ];
}

bool _declaresGoldenTag(StepContext ctx, String file) {
  if (!ctx.ws.exists(file)) {
    return false;
  }
  try {
    final Object? doc = loadYaml(ctx.ws.read(file));
    final Object? tags = doc is YamlMap ? doc['tags'] : null;
    return tags is YamlMap && tags.containsKey('golden');
  } on YamlException {
    return false;
  }
}

List<String> redProblems({
  required String tdd,
  required bool fix,
  required List<String> missing,
  required List<String> failing,
  required List<String> libChanges,
  required bool stubsDeclared,
  required int stubs,
  List<String> passing = const <String>[],
  int wrongReason = 0,
}) {
  final List<String> problems = <String>[];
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
