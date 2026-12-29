import 'package:agentctl/src/core/dart_source.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/gates/domain/fallback_coverage.dart';
import 'package:agentctl/src/gates/domain/flutter_tests.dart';
import 'package:agentctl/src/gates/domain/step_context.dart';
import 'package:agentctl/src/gates/domain/subject_double.dart';
import 'package:agentctl/src/gates/domain/tautology_forms.dart';
import 'package:agentctl/src/gates/presentation/autofix.dart';
import 'package:agentctl/src/gates/presentation/polish_gate.dart'
    show customLintViolations;
import 'package:agentctl/src/gates/presentation/scope_verdicts.dart';
import 'package:agentctl/src/gates/presentation/subject_checks.dart';
import 'package:agentctl/src/plan/domain/breaking_symbols.dart';
import 'package:agentctl/src/plan/domain/existing_tests.dart';
import 'package:agentctl/src/plan/domain/spec.dart';
import 'package:agentctl/src/workspace/domain/entities/git_entities.dart';
import 'package:agentctl/src/workspace/domain/shell.dart';
import 'package:agentctl/src/workspace/domain/test_paths.dart';
import 'package:agentctl/src/workspace/domain/virtual_display.dart';
import 'package:yaml/yaml.dart';

part 'red_checks.dart';
part 'red_gate_cases.dart';

final RegExp _diagnostic = RegExp(
  r'^\s*(?:error|warning|info) - (\S+?):(\d+):\d+ - .* - (\S+)\s*$',
  multiLine: true,
);

Future<List<String>> _analyzeTests(StepContext ctx) async {
  await fixAndFormat(ctx);
  final List<String> files = <String>[
    for (final String dir in ctx.packageDirs) ...await ctx.testFiles(dir),
  ];
  if (files.isEmpty) {
    return const <String>[];
  }
  final ProcResult r = await ctx.ws.run('dart', <String>[
    'analyze',
    ...analyzerFlags(ctx.step.verify),
    ...files,
  ]);
  final List<String> findings = analyzerFindings(r.stdout);
  if (findings.isEmpty && !r.ok) {
    return <String>['dart analyze failed: ${tail(r.output, 5)}'];
  }
  return <String>[
    for (final String f in findings)
      if (_isTestTreeFinding(f)) f,
  ];
}

Future<List<String>> _fallbackProblems(StepContext ctx) async => <String>[
  for (final FallbackGap g in await stepFallbackGaps(ctx))
    '${g.file}:${g.line} matches ${g.type}, which has no fallback — ${g.hint}',
];

bool _isTestTreeFinding(String finding) =>
    finding.substring(0, finding.indexOf(':')).split('/').contains('test');

List<String> analyzerFlags(List<String> verify) {
  for (final String command in verify) {
    final RegExpMatch? m = RegExp(r'\bdart analyze\b([^&|;]*)')
        .firstMatch(command);
    if (m != null) {
      return _flagTokens(m[1]!);
    }
  }
  return const <String>['--fatal-infos'];
}

List<String> _flagTokens(String args) => <String>[
  for (final String t in args.split(RegExp(r'\s+')))
    if (t.startsWith('-')) t,
];

List<String> analyzerFindings(String output) => <String>[
  for (final RegExpMatch m in _diagnostic.allMatches(output))
    '${m[1]}:${m[2]} ${m[3]}',
];

List<String> analyzerProblems(List<String> findings) => findings.isEmpty
    ? const <String>[]
    : <String>[
        '${findings.length} analyzer finding(s) in test files: ${findings.join(', ')}',
      ];

List<ExistingTestHit> _deletedSymbolHits(StepContext ctx) {
  final List<String> symbols = <String>[
    for (final BreakingSymbol s in breakingSymbols(ctx.step))
      if (s.origin == BreakingOrigin.doBullet) s.name,
  ];
  if (symbols.isEmpty) {
    return const <ExistingTestHit>[];
  }
  return existingTestHits(
    ctx.ws,
    stepTestScopeDirs(ctx.ws, ctx.step.packages),
    symbols,
  );
}

List<String> deletedSymbolProblems(List<ExistingTestHit> hits) => <String>[
  for (final ExistingTestHit h in hits)
    '${h.file}:${h.line} still names deleted ${h.symbol}',
];

Future<GateResult> red(StepContext ctx, {bool fix = false}) async {
  final Step step = ctx.step;
  if (step.tdd == 'none') {
    return GateResult('red', ok: true, summary: 'tdd: none — no red phase');
  }

  final _RedCases r = _RedCases(
    ctx,
    judgeReason: !fix && step.tdd != 'characterize',
    subjects: subjectNames(ctx),
  );
  final GateResult? unavailable = await _runCases(r);
  if (unavailable != null) {
    return unavailable;
  }
  r.missing.addAll(_missingGoldens(ctx));
  final ({int stubs, List<String> libChanges}) lib = await _libChanges(ctx);
  final List<String> outsideTests = await outsideTestsVerdict(
    ctx,
    await ctx.agentChanges(),
  );
  r.wrongReason.addAll(<Map<String, String>>[
    for (final String file in outsideTests) _outsideTestReason(file),
  ]);
  r.problems.addAll(<String>[
    for (final String file in outsideTests) '$file changed outside tests:',
  ]);
  final List<String> analyzer = await _analyzeTests(ctx);
  final List<String> duplicates = await _duplicateDoubles(ctx);
  r.problems.addAll(analyzerProblems(analyzer));
  r.problems.addAll(await _fallbackProblems(ctx));
  final List<ExistingTestHit> deletedRefs = _deletedSymbolHits(ctx);
  r.problems.addAll(deletedSymbolProblems(deletedRefs));
  final List<({String file, SubjectDouble hit})> doubles = subjectDoubleHits(
    ctx,
  );
  r.problems.addAll(subjectDoubleProblems(doubles));
  final List<String> casesMissing = casesMissingSubject(ctx);
  r.problems.addAll(casesMissing);
  r.problems.addAll(duplicates);
  if (r.problems.isEmpty) {
    r.problems.addAll(
      redProblems(
        tdd: step.tdd,
        fix: fix,
        missing: r.missing,
        failing: r.unplannedFailing,
        passing: r.unexpected,
        wrongReason: r.wrongReason.length,
        libChanges: lib.libChanges,
        stubsDeclared: step.stubsThrow,
        stubs: lib.stubs,
      ),
    );
  }
  final List<String> goldenSetup = _goldenSetupProblems(ctx);
  r.problems.addAll(goldenSetup);

  return _redResult(
    r,
    _RedStatic(
      libChanges: lib.libChanges,
      stubs: lib.stubs,
      analyzer: analyzer,
      duplicates: duplicates,
      casesMissing: casesMissing,
      deletedRefs: deletedRefs,
      doubles: doubles,
      goldenSetup: goldenSetup,
    ),
  );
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
  final List<String> problems = <String>[
    if (missing.isNotEmpty) '${missing.length} planned case(s) not found',
  ];
  if (tdd == 'characterize') {
    problems.addAll(_characterizeProblems(failing, libChanges));
    return problems;
  }
  if (fix) {
    return problems;
  }
  problems.addAll(<String>[
    if (passing.isNotEmpty)
      '${passing.length} planned case(s) pass before any implementation',
    if (wrongReason > 0)
      '$wrongReason case(s) fail on test setup, not on the behaviour',
    if (missing.isEmpty && failing.isEmpty)
      'no planned case fails — nothing is pinned by these tests',
    if (stubsDeclared && stubs == 0)
      "step declares stubs but no UnimplementedError('$stubMarker') was found",
  ]);
  return problems;
}
