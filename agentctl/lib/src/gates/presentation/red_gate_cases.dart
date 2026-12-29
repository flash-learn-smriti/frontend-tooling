part of 'red_gate.dart';

final class _RedCases {
  _RedCases(this.ctx, {required this.judgeReason, required this.subjects});

  final StepContext ctx;

  final bool judgeReason;

  final Set<String> subjects;

  final List<String> problems = <String>[];

  final List<String> missing = <String>[];

  final List<String> failing = <String>[];

  final List<String> passing = <String>[];

  final List<String> plannedFailing = <String>[];

  final List<Map<String, String>> wrongReason = <Map<String, String>>[];

  final List<Map<String, String>> unclassified = <Map<String, String>>[];

  final List<String> unexpected = <String>[];

  final Map<String, Object?> details = <String, Object?>{};

  List<String> get unplannedFailing => <String>[
    for (final String f in failing)
      if (!plannedFailing.contains(f)) f,
  ];
}

final class _RedStatic {
  const _RedStatic({
    required this.libChanges,
    required this.stubs,
    required this.analyzer,
    required this.duplicates,
    required this.casesMissing,
    required this.deletedRefs,
    required this.doubles,
    required this.goldenSetup,
  });

  final List<String> libChanges;

  final int stubs;

  final List<String> analyzer;

  final List<String> duplicates;

  final List<String> casesMissing;

  final List<ExistingTestHit> deletedRefs;

  final List<({String file, SubjectDouble hit})> doubles;

  final List<String> goldenSetup;
}

Future<GateResult?> _runCases(_RedCases r) async {
  for (final MapEntry<String, List<String>>(
        key: String dir,
        value: List<String> files,
      )
      in r.ctx.testsByPackage().entries) {
    final TestRun run;
    try {
      run = await runFlutterTests(r.ctx.ws, dir, files);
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
      r.problems.add('$dir: tests do not compile');
      r.details['$dir.load_errors'] = run.loadErrors;
      r.details['$dir.output'] = run.rawTail;
      continue;
    }
    r.details['$dir.tests'] = <Map<String, Object?>>[
      for (final TestOutcome t in run.tests) t.toJson(),
    ];
    for (final TestSpec spec in r.ctx.step.tests.where(
      (TestSpec t) => t.file.startsWith('$dir/'),
    )) {
      _judgeSpec(r, dir, spec, run);
    }
  }
  return null;
}

void _judgeSpec(_RedCases r, String dir, TestSpec spec, TestRun run) {
  for (final String c in spec.cases) {
    final Iterable<TestOutcome> hits = run.hits(spec.file, dir, c);
    if (hits.isEmpty) {
      r.missing.add('${spec.file}: "$c"');
    } else if (hits.every((TestOutcome t) => t.passed)) {
      _judgePassing(r, spec, c);
    } else {
      _judgeFailing(r, spec, c, hits);
    }
  }
}

void _judgePassing(_RedCases r, TestSpec spec, String c) {
  r.passing.add('${spec.file}: "$c"');
  if (r.judgeReason && !r.ctx.step.passesAtRed.contains(c)) {
    r.unexpected.add('${spec.file}: "$c"');
  }
}

void _judgeFailing(
  _RedCases r,
  TestSpec spec,
  String c,
  Iterable<TestOutcome> hits,
) {
  r.failing.add('${spec.file}: "$c"');
  if (r.ctx.step.tdd == 'characterize' && isIntegrationTest(spec.file)) {
    r.plannedFailing.add('${spec.file}: "$c"');
  }
  if (r.judgeReason) {
    _classify(
      '${spec.file}: "$c"',
      hits.where((TestOutcome t) => !t.passed),
      r.wrongReason,
      r.unclassified,
      body: _caseBody(r.ctx, spec.file, c),
      subjects: r.subjects,
    );
  }
}

String? _caseBody(StepContext ctx, String file, String c) =>
    ctx.ws.exists(file) ? caseBodyOf(ctx.ws.read(file), c) : null;

List<String> _missingGoldens(StepContext ctx) => <String>[
  for (final String g in ctx.step.goldens)
    if (!ctx.ws.exists(g)) '$g (golden test missing)',
];

Future<({int stubs, List<String> libChanges})> _libChanges(
  StepContext ctx,
) async {
  int stubs = 0;
  final List<String> libChanges = <String>[];
  for (final Change c in await ctx.changesSinceBase()) {
    if (c.status == 'D' || c.isTest || !c.isDart || isGenerated(c.path)) {
      continue;
    }
    libChanges.add(c.path);
    stubs += stubCount(ctx.ws.read(c.path));
  }
  return (stubs: stubs, libChanges: libChanges);
}

Map<String, String> _outsideTestReason(String file) => <String, String>{
  'case': file,
  'kind': 'outside_tests',
  'error': "test file changed outside the step's tests:",
  'hint': 'keep test edits to tests: files, or move a case only when moves: lists it',
};

GateResult _redResult(_RedCases r, _RedStatic s) => GateResult(
  'red',
  ok: r.problems.isEmpty,
  summary: r.problems.isEmpty
      ? '${r.failing.length} failing, ${r.passing.length} already passing — red is valid'
      : r.problems.join('; '),
  data: _redData(r, s),
  details: r.details,
);

Map<String, Object?> _redData(_RedCases r, _RedStatic s) => <String, Object?>{
  'failing': r.failing.length,
  'already_passing': r.judgeReason ? r.unexpected : r.passing,
  'missing_cases': r.missing,
  'wrong_reason': r.wrongReason,
  'unclassified': r.unclassified,
  'lib_changes': s.libChanges,
  'analyzer': s.analyzer,
  'subject_doubles': <String>[
    for (final ({String file, SubjectDouble hit}) h in s.doubles)
      '${h.file}:${h.hit.line} ${h.hit.type}',
  ],
  'cases_missing_subject': s.casesMissing,
  'deleted_symbol_refs': <String>[
    for (final ExistingTestHit h in s.deletedRefs)
      '${h.file}:${h.line} ${h.symbol}',
  ],
  'stubs': s.stubs,
  'golden_setup': s.goldenSetup,
  'duplicate_doubles': s.duplicates,
  if (r.ctx.step.tdd == 'characterize') ...<String, Object?>{
    'characterize_failing': r.unplannedFailing,
    'characterize_planned': r.plannedFailing,
  },
};

List<String> _characterizeProblems(
  List<String> failing,
  List<String> libChanges,
) => <String>[
  if (failing.isNotEmpty)
    'characterize: ${failing.length} planned case(s) fail: ${failing.join(', ')}',
  if (libChanges.isNotEmpty)
    'characterize: lib file(s) changed: ${libChanges.join(', ')}',
];
