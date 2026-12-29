import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:ws_runner/src/io/io_host_files.dart';
import 'package:ws_runner/src/quality/benchmark_coverage.dart';
import 'package:ws_runner/src/quality/boolean_complexity.dart';
import 'package:ws_runner/src/quality/branch_coverage.dart';
import 'package:ws_runner/src/quality/cognitive_complexity.dart';
import 'package:ws_runner/src/quality/cohesion.dart';
import 'package:ws_runner/src/quality/computational_isolation.dart';
import 'package:ws_runner/src/quality/context.dart';
import 'package:ws_runner/src/quality/crap.dart';
import 'package:ws_runner/src/quality/cyclomatic_complexity.dart';
import 'package:ws_runner/src/quality/dead_code.dart';
import 'package:ws_runner/src/quality/dependency_cycles.dart';
import 'package:ws_runner/src/quality/dependency_fan_out.dart';
import 'package:ws_runner/src/quality/duplication.dart';
import 'package:ws_runner/src/quality/hidden_dependencies.dart';
import 'package:ws_runner/src/quality/inheritance_depth.dart';
import 'package:ws_runner/src/quality/mutation_score.dart';
import 'package:ws_runner/src/quality/nesting_depth.dart';
import 'package:ws_runner/src/quality/parameter_count.dart';
import 'package:ws_runner/src/quality/quality_ignore_filter.dart';
import 'package:ws_runner/src/quality/quality_rules.dart';
import 'package:ws_runner/src/quality/quality_targets.dart';
import 'package:ws_runner/src/quality/weighted_methods.dart';
import 'package:ws_runner/src/quality/widget_complexity.dart';
import 'package:ws_runner/src/workspace/host_files.dart';

// quality-ignore: parameter-count — runQuality is the one entry point and its ten options are independent flags, scopes and streams that each caller sets alone, so a bag class would only move the list.

typedef _RuleCheck = FutureOr<void> Function(QualityContext context);

Future<int> runQuality(
  String root, {
  required StringSink out,
  required StringSink err,
  List<String> files = const <String>[],
  List<String> rules = const <String>[],
  String? evidence,
  bool requireEvidence = false,
  bool fatalWarnings = false,
  bool list = false,
  HostFiles hostFiles = const IoHostFiles(),
}) async {
  final Map<String, _RuleCheck> all = _registry(root, hostFiles);
  final _Report report = list
      ? _listing(all)
      : await _check(
          all,
          _Request(
            root,
            files: files,
            rules: rules,
            evidence: evidence,
            requireEvidence: requireEvidence,
            fatalWarnings: fatalWarnings,
            hostFiles: hostFiles,
          ),
        );
  report.lines.forEach(out.writeln);
  report.errors.forEach(err.writeln);
  return report.status;
}

/// The options of one check run, bundled for the helpers.
class _Request {
  const _Request(
    this.root, {
    required this.files,
    required this.rules,
    required this.evidence,
    required this.requireEvidence,
    required this.fatalWarnings,
    required this.hostFiles,
  });

  final String root;
  final List<String> files;
  final List<String> rules;
  final String? evidence;
  final bool requireEvidence;
  final bool fatalWarnings;
  final HostFiles hostFiles;
}

_Report _listing(Map<String, _RuleCheck> all) =>
    _Report(<String>[...all.keys.toList()..sort()], const <String>[], 0);

Future<_Report> _check(Map<String, _RuleCheck> all, _Request request) async {
  final List<String> selected = request.rules.isEmpty
      ? all.keys.toList()
      : request.rules.toSet().toList();
  final List<String> unknown = selected
      .where((String id) => !all.containsKey(id))
      .toList();
  if (unknown.isNotEmpty) {
    return _Report(const <String>[], <String>[
      'unknown quality rule(s): ${unknown.join(', ')}',
    ], 2);
  }
  try {
    return await _checkSelected(all, selected, request);
  } on FormatException catch (error) {
    return _Report(const <String>[], <String>[error.message], 2);
  } on FileSystemException catch (error) {
    return _Report(const <String>[], <String>[error.message], 2);
  }
}

Future<_Report> _checkSelected(
  Map<String, _RuleCheck> all,
  List<String> selected,
  _Request request,
) async {
  final (Set<String> targets, List<String>? wholeRoot) = selectQualityTargets(
    request.root,
    request.files,
    request.hostFiles,
  );
  final Map<String, String> sources = _readSources(
    request.root,
    targets,
    wholeRoot,
    selected,
    request.hostFiles,
  );
  final QualityContext context = _contextFor(
    request.root,
    targets,
    sources,
    request.evidence,
    request.hostFiles,
  );
  final _RuleRun run = await _runRules(selected, all, context);
  return _report(
    context,
    run,
    fatalWarnings: request.fatalWarnings,
    requireEvidence: request.requireEvidence,
  );
}

QualityContext _contextFor(
  String root,
  Set<String> targets,
  Map<String, String> sources,
  String? evidence,
  HostFiles hostFiles,
) {
  if (targets.difference(sources.keys.toSet()).isNotEmpty) {
    throw const FormatException('quality targets are missing source files');
  }
  final QualityContext context = QualityContext(
    sources,
    targets: targets,
    packageName: (String dir) => packageNameOf(root, dir, hostFiles),
    isSource: (String path) => isScannedSource(root, path, hostFiles),
    evidence: _readEvidence(root, evidence, hostFiles),
  );
  for (final String path in targets) {
    context.unit(path);
  }
  return context;
}

Map<String, _RuleCheck> _registry(String root, HostFiles hostFiles) =>
    <String, _RuleCheck>{
      'benchmark-coverage': checkBenchmarkCoverage,
      'boolean-complexity': checkBooleanComplexity,
      'branch-coverage': checkBranchCoverage,
      'cognitive-complexity': checkCognitiveComplexity,
      'cohesion': checkCohesion,
      'computational-isolation': checkComputationalIsolation,
      'crap': checkCrap,
      'cyclomatic-complexity': checkCyclomaticComplexity,
      'dead-code': (QualityContext context) => checkDeadCode(
        context,
        root: root,
        inputs: _deadCodeInputs(root, hostFiles),
        files: hostFiles,
      ),
      'dependency-cycles': checkDependencyCycles,
      'dependency-fan-out': checkDependencyFanOut,
      'duplication': checkDuplication,
      'hidden-dependencies': checkHiddenDependencies,
      'inheritance-depth': checkInheritanceDepth,
      'mutation-score': checkMutationScore,
      'nesting-depth': checkNestingDepth,
      'parameter-count': checkParameterCount,
      'weighted-methods': checkWeightedMethods,
      'widget-complexity': checkWidgetComplexity,
    };

Map<String, bool> _deadCodeInputs(String root, HostFiles hostFiles) =>
    <String, bool>{
      for (final String path in dartFilesUnder(
        root,
        hostFiles: hostFiles,
        allSources: true,
      ))
        path: !inLib(path) || excludedCollectionPath(path),
    };

Map<String, String> _readSources(
  String root,
  Set<String> targets,
  List<String>? wholeRoot,
  List<String> selected,
  HostFiles hostFiles,
) => <String, String>{
  for (final String path in _sourcePaths(
    root,
    targets,
    wholeRoot,
    selected,
    hostFiles,
  ))
    path: hostFiles.file(p.join(root, path)).readAsStringSync(),
};

Iterable<String> _sourcePaths(
  String root,
  Set<String> targets,
  List<String>? wholeRoot,
  List<String> selected,
  HostFiles hostFiles,
) {
  final bool needsWorkspace = selected.any(crossFileQualityRules.contains);
  if (!needsWorkspace) {
    return targets;
  }
  return wholeRoot ?? dartFilesUnder(root, hostFiles: hostFiles).toList();
}

Map<String, Object?> _readEvidence(
  String root,
  String? evidence,
  HostFiles hostFiles,
) {
  if (evidence == null) {
    return <String, Object?>{};
  }
  final String evidencePath = p.isAbsolute(evidence)
      ? evidence
      : p.join(root, evidence);
  final Object? decoded = jsonDecode(
    hostFiles.file(evidencePath).readAsStringSync(),
  );
  if (decoded is! Map<String, Object?>) {
    throw const FormatException('evidence must be a JSON object');
  }
  return decoded;
}

class _RuleRun {
  const _RuleRun(this.incomplete, this.completed);

  final List<String> incomplete;
  final Set<String> completed;
}

Future<_RuleRun> _runRules(
  List<String> selected,
  Map<String, _RuleCheck> all,
  QualityContext context,
) async {
  final List<String> incomplete = <String>[];
  final Set<String> completed = <String>{};
  for (final String id in selected) {
    try {
      await all[id]!(context);
      completed.add(id);
    } on FormatException catch (error) {
      incomplete.add(error.message);
    }
  }
  return _RuleRun(incomplete, completed);
}

class _Report {
  const _Report(this.lines, this.errors, this.status);

  final List<String> lines;
  final List<String> errors;
  final int status;
}

_Report _report(
  QualityContext context,
  _RuleRun run, {
  required bool fatalWarnings,
  required bool requireEvidence,
}) {
  final QualityIgnoreOutcome outcome = applyQualityIgnores(
    context,
    completed: run.completed,
  );
  final List<String> lines = _reportLines(outcome, context.missing);
  if (run.incomplete.isNotEmpty) {
    return _Report(lines, run.incomplete, 2);
  }
  final int status = _exitCode(
    outcome.findings,
    context.missing,
    fatalWarnings: fatalWarnings,
    requireEvidence: requireEvidence,
  );
  return _Report(lines, const <String>[], status);
}

List<String> _reportLines(
  QualityIgnoreOutcome outcome,
  Map<String, String> missing,
) {
  final List<QualityFinding> findings = outcome.findings
    ..sort(_compareFindings);
  return <String>[
    for (final QualityFinding finding in findings)
      '${finding.rule}: ${finding.path}:${finding.line}: ${finding.message}',
    if (outcome.ignored > 0) '${outcome.ignored} finding(s) ignored',
    for (final String id in missing.keys.toList()..sort())
      '$id: missing evidence: ${missing[id]}',
  ];
}

int _exitCode(
  List<QualityFinding> findings,
  Map<String, String> missing, {
  required bool fatalWarnings,
  required bool requireEvidence,
}) {
  final bool hasFatalFinding =
      findings.isNotEmpty &&
      (fatalWarnings ||
          findings.any(
            (QualityFinding f) => hardQualityRules.contains(f.rule),
          ));
  final bool hasRequiredMissingEvidence = requireEvidence && missing.isNotEmpty;
  return hasFatalFinding || hasRequiredMissingEvidence ? 1 : 0;
}

int _compareFindings(QualityFinding a, QualityFinding b) {
  for (final int order in <int>[
    a.rule.compareTo(b.rule),
    a.path.compareTo(b.path),
    a.line.compareTo(b.line),
  ]) {
    if (order != 0) {
      return order;
    }
  }
  return a.message.compareTo(b.message);
}
