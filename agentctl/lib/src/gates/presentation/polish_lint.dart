part of 'polish_gate.dart';

class LintResult {
  LintResult(
    this.diagnostics,
    this.boundaries, [
    this.custom = const <String>[],
    this.carried = const <String>[],
  ]);

  final List<Diagnostic> diagnostics;
  final List<String> boundaries;
  final List<String> custom;
  final List<String> carried;

  bool get clean => diagnostics.isEmpty && boundaries.isEmpty && custom.isEmpty;
}

Future<List<String>> agentsSyncViolations(Workspace ws) async {
  if (!HostProfile.current.syncsAgentDocs) {
    return const <String>[];
  }
  final ProcResult r = await ws.run(
    'dart',
    HostProfile.current.wsArgs(<String>['agents-sync']),
  );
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
}) async {
  final List<Diagnostic> diagnostics = await analyze(ctx.ws, ctx.packageDirs);
  final List<String> custom = <String>[
    ...sync,
    if (ctx.packageDirs.isNotEmpty)
      ...await customLintViolations(ctx.ws, ctx.packageDirs),
  ];
  final List<String> carried = <String>[];
  String note(CarriedDiagnostic c) =>
      '${c.rule} ${c.file} (cleared by ${c.clearedBy})';
  CarriedDiagnostic? listed(String rule, String file) {
    for (final CarriedDiagnostic c in ctx.step.carries) {
      if (c.rule.toLowerCase() == rule && c.file == file) {
        return c;
      }
    }
    return null;
  }

  final List<Diagnostic> kept = <Diagnostic>[];
  for (final Diagnostic d in diagnostics) {
    final CarriedDiagnostic? c = listed(d.code, d.path);
    if (c == null) {
      kept.add(d);
    } else {
      carried.add(note(c));
    }
  }
  final List<String> keptCustom = <String>[];
  for (final String v in custom) {
    final RegExpMatch? m = _customLine.firstMatch(v);
    final CarriedDiagnostic? c = m == null
        ? null
        : listed(m[2]!.toLowerCase(), m[1]!.replaceFirst(RegExp(r':\d+$'), ''));
    if (c == null) {
      keptCustom.add(v);
    } else {
      carried.add(note(c));
    }
  }
  return LintResult(
    kept,
    ctx.packageDirs.isEmpty
        ? const <String>[]
        : await importBoundaryViolations(ctx.ws, ctx.packageDirs),
    keptCustom,
    carried.toSet().toList(),
  );
}

const int _namedCap = 6;

final RegExp _customLine = RegExp(r'^(\S+:\d+) (\S+?): ');

String _ruleAt(String violation) {
  final RegExpMatch? m = _customLine.firstMatch(violation);
  return m == null ? violation.split(' (').first : '${m[2]} ${m[1]}';
}

String _named(List<String> entries) {
  if (entries.isEmpty) {
    return '';
  }
  final String shown = entries.take(_namedCap).join(', ');
  final int rest = entries.length - _namedCap;
  return ': $shown${rest > 0 ? ', +$rest more' : ''}';
}

GateResult _lintVerdict(String gate, List<String> prior, LintResult lint) {
  final List<String> problems = <String>[
    ...prior,
    if (lint.diagnostics.isNotEmpty)
      '${lint.diagnostics.length} analyzer diagnostic(s)${_named(<String>[for (final Diagnostic d in lint.diagnostics) '${d.code} ${d.path}:${d.line}'])}',
    if (lint.boundaries.isNotEmpty)
      '${lint.boundaries.length} import-boundary violation(s)',
    if (lint.custom.isNotEmpty)
      '${lint.custom.length} custom lint violation(s)${_named(<String>[for (final String c in lint.custom) _ruleAt(c)])}',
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
      if (lint.carried.isNotEmpty) 'carried': lint.carried,
    },
  );
}
