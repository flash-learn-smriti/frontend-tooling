part of 'polish_gate.dart';

class LintResult {
  LintResult(
    this.diagnostics,
    this.boundaries, [
    this.custom = const <String>[],
  ]);

  final List<Diagnostic> diagnostics;
  final List<String> boundaries;
  final List<String> custom;

  bool get clean => diagnostics.isEmpty && boundaries.isEmpty && custom.isEmpty;
}

Future<List<String>> agentsSyncViolations(Workspace ws) async {
  final ProcResult r = await ws.run('dart', <String>[
    'run',
    'tool/ws_runner/bin/ws.dart',
    'agents-sync',
  ]);
  if (r.ok) {
    return const <String>[];
  }
  final List<String> found = <String>[
    for (final String line in const LineSplitter().convert(r.output))
      if (line.trim().isNotEmpty) line.trim(),
  ];
  return found.isNotEmpty ? found : <String>['agents-sync failed'];
}

Future<LintResult> _lint(
  StepContext ctx, {
  List<String> sync = const <String>[],
}) async => LintResult(
  await analyze(ctx.ws, ctx.packageDirs),
  ctx.packageDirs.isEmpty
      ? const <String>[]
      : await importBoundaryViolations(ctx.ws, ctx.packageDirs),
  <String>[
    ...sync,
    if (ctx.packageDirs.isNotEmpty)
      ...await customLintViolations(ctx.ws, ctx.packageDirs),
  ],
);

GateResult _lintVerdict(String gate, List<String> prior, LintResult lint) {
  final List<String> problems = <String>[
    ...prior,
    if (lint.diagnostics.isNotEmpty)
      '${lint.diagnostics.length} analyzer diagnostic(s)',
    if (lint.boundaries.isNotEmpty)
      '${lint.boundaries.length} import-boundary violation(s)',
    if (lint.custom.isNotEmpty)
      '${lint.custom.length} custom lint violation(s)',
  ];
  return GateResult(
    gate,
    ok: problems.isEmpty,
    summary: problems.isEmpty ? 'clean' : problems.join('; '),
    data: <String, Object?>{
      'diagnostics': <String>[
        for (final Diagnostic d in lint.diagnostics.take(40)) '$d',
      ],
      'boundary_violations': lint.boundaries,
      'custom_lint': lint.custom.take(40).toList(),
      if (prior.isNotEmpty) 'regressions': prior,
    },
  );
}
