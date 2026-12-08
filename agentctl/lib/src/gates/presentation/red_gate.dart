import 'package:agentctl/src/agents/domain/brief_ids.dart';
import 'package:agentctl/src/core/dart_source.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/gates/domain/assertion_reasons.dart';
import 'package:agentctl/src/gates/domain/fallback_coverage.dart';
import 'package:agentctl/src/gates/domain/flutter_tests.dart';
import 'package:agentctl/src/gates/domain/step_context.dart';
import 'package:agentctl/src/gates/domain/subject_double.dart';
import 'package:agentctl/src/gates/domain/tautology_forms.dart';
import 'package:agentctl/src/gates/presentation/subject_checks.dart';
import 'package:agentctl/src/plan/domain/breaking_symbols.dart';
import 'package:agentctl/src/plan/domain/entities/linked_note.dart';
import 'package:agentctl/src/plan/domain/existing_tests.dart';
import 'package:agentctl/src/plan/domain/spec.dart';
import 'package:agentctl/src/plan/domain/spec_notes.dart';
import 'package:agentctl/src/workspace/domain/entities/git_entities.dart';
import 'package:agentctl/src/workspace/domain/shell.dart';
import 'package:agentctl/src/workspace/domain/virtual_display.dart';
import 'package:yaml/yaml.dart';

final RegExp _diagnostic = RegExp(
  r'^\s*(?:error|warning|info) - (\S+?):(\d+):\d+ - .* - (\S+)\s*$',
  multiLine: true,
);

Future<List<String>> _touchedTestFiles(StepContext ctx) async => <String>[
  for (final Change c in await ctx.changesSinceBase())
    if (c.status != 'D' &&
        c.isTest &&
        c.isDart &&
        !isGenerated(c.path) &&
        ctx.inStepPackages(c.path) &&
        ctx.ws.exists(c.path))
      c.path,
];

Future<List<String>> _analyzeTests(StepContext ctx) async {
  final List<String> touched = await _touchedTestFiles(ctx);
  if (touched.isNotEmpty) {
    await ctx.ws.run('dart', <String>['fix', '--apply', ...touched]);
    await ctx.ws.run('dart', <String>['format', ...touched]);
  }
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

List<String> _assertionReasonFindings(StepContext ctx) {
  final Plan plan = ctx.plan;
  final Set<String> ids = briefIds(
    ctx.step,
    ctx.ws.exists('${plan.dir}/plan.md')
        ? ctx.ws.read('${plan.dir}/plan.md')
        : '',
    ctx.ws.exists(plan.requirements) ? ctx.ws.read(plan.requirements) : '',
    notes: plan.format >= 4 ? specNotes(ctx.ws, plan) : const <LinkedNote>[],
  );
  return <String>[
    for (final String file in stepTestFiles(ctx))
      for (final String problem in assertionReasonProblems(
        ctx.ws.read(file),
        ids,
      ))
        '$file assertion_reason: $problem; see $assertionReasonsDocs',
  ];
}

bool _isTestTreeFinding(String finding) =>
    finding.substring(0, finding.indexOf(':')).split('/').contains('test');

List<String> analyzerFlags(List<String> verify) {
  for (final String command in verify) {
    final RegExpMatch? m = RegExp(r'\bdart analyze\b([^&|;]*)')
        .firstMatch(command);
    if (m != null) {
      return <String>[
        for (final String t in m[1]!.split(RegExp(r'\s+')))
          if (t.startsWith('-')) t,
      ];
    }
  }
  return const <String>['--fatal-infos'];
}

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

  final List<String> problems = <String>[];
  final List<String> missing = <String>[];
  final List<String> failing = <String>[];
  final List<String> passing = <String>[];
  final List<Map<String, String>> wrongReason = <Map<String, String>>[];
  final List<Map<String, String>> unclassified = <Map<String, String>>[];
  final Map<String, Object?> details = <String, Object?>{};
  final bool judgeReason = !fix && step.tdd != 'characterize';
  final List<String> unexpected = <String>[];
  final Set<String> subjects = subjectNames(ctx);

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
              body: ctx.ws.exists(spec.file)
                  ? caseBodyOf(ctx.ws.read(spec.file), c)
                  : null,
              subjects: subjects,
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
  final List<String> analyzer = await _analyzeTests(ctx);
  problems
    ..addAll(analyzerProblems(analyzer))
    ..addAll(await _fallbackProblems(ctx));
  final List<ExistingTestHit> deletedRefs = _deletedSymbolHits(ctx);
  problems.addAll(deletedSymbolProblems(deletedRefs));
  final List<({String file, SubjectDouble hit})> doubles = subjectDoubleHits(
    ctx,
  );
  problems.addAll(subjectDoubleProblems(doubles));
  final List<String> casesMissing = casesMissingSubject(ctx);
  problems
    ..addAll(casesMissing)
    ..addAll(_assertionReasonFindings(ctx));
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
      'analyzer': analyzer,
      'subject_doubles': <String>[
        for (final ({String file, SubjectDouble hit}) h in doubles)
          '${h.file}:${h.hit.line} ${h.hit.type}',
      ],
      'cases_missing_subject': casesMissing,
      'deleted_symbol_refs': <String>[
        for (final ExistingTestHit h in deletedRefs)
          '${h.file}:${h.line} ${h.symbol}',
      ],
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
  List<Map<String, String>> unclassified, {
  required String? body,
  required Set<String> subjects,
}) {
  final String error =
      <String>[
        for (final TestOutcome t in hits)
          if (t.errors.isNotEmpty) t.errors.first,
      ].firstOrNull ??
      '';
  final String line = _headline(error);
  final FailureKind kind = failureKind(error);
  if (kind == FailureKind.harness) {
    final ({String hint, String line}) cause = harnessError(error)!;
    wrongReason.add(<String, String>{
      'case': name,
      'kind': FailureKind.harness.name,
      'error': cause.line.trim(),
      'hint': cause.hint,
    });
    return;
  }
  final String? form = body == null ? null : tautologyForm(body, subjects);
  if (form == 'self-comparison' ||
      (form == 'no-subject' && kind == FailureKind.assertion)) {
    wrongReason.add(<String, String>{
      'case': name,
      'kind': 'tautology',
      'error': line,
      'hint':
          'the case ${form == 'self-comparison' ? 'compares two calls of the subject' : 'asserts without reaching the subject'}; see $tautologyDocs',
    });
    return;
  }
  if (kind == FailureKind.unknown) {
    unclassified.add(<String, String>{'case': name, 'error': line});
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
