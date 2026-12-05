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

Future<LintResult> _lint(StepContext ctx) async => LintResult(
  await analyze(ctx.ws, ctx.packageDirs),
  ctx.packageDirs.isEmpty
      ? const <String>[]
      : await importBoundaryViolations(ctx.ws, ctx.packageDirs),
  ctx.packageDirs.isEmpty
      ? const <String>[]
      : await customLintViolations(ctx.ws, ctx.packageDirs),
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
