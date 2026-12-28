import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:ws_runner/src/lint/lib_sources.dart';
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
import 'package:ws_runner/src/quality/weighted_methods.dart';
import 'package:ws_runner/src/quality/widget_complexity.dart';

int runQuality(
  String root, {
  required StringSink out,
  required StringSink err,
  List<String> files = const <String>[],
  List<String> rules = const <String>[],
  String? evidence,
  bool requireEvidence = false,
  bool fatalWarnings = false,
  bool list = false,
}) {
  final Map<String, void Function(QualityContext)> all =
      <String, void Function(QualityContext)>{
        'benchmark-coverage': checkBenchmarkCoverage,
        'boolean-complexity': checkBooleanComplexity,
        'branch-coverage': checkBranchCoverage,
        'cognitive-complexity': checkCognitiveComplexity,
        'cohesion': checkCohesion,
        'computational-isolation': checkComputationalIsolation,
        'crap': checkCrap,
        'cyclomatic-complexity': checkCyclomaticComplexity,
        'dead-code': checkDeadCode,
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
  if (list) {
    for (final String id in all.keys.toList()..sort()) {
      out.writeln(id);
    }
    return 0;
  }
  final List<String> selected = rules.isEmpty
      ? all.keys.toList()
      : rules.toSet().toList();
  final List<String> unknown = selected
      .where((String id) => !all.containsKey(id))
      .toList();
  if (unknown.isNotEmpty) {
    err.writeln('unknown quality rule(s): ${unknown.join(', ')}');
    return 2;
  }
  final Map<String, String> sources = <String, String>{};
  try {
    final Set<String> targets = <String>{};
    bool includesRoot = files.isEmpty;
    final List<(String, String)> scopes = <(String, String)>[];
    for (final String scope in files) {
      final String absolute = p.normalize(
        p.isAbsolute(scope) ? scope : p.join(root, scope),
      );
      final String? relative = rootRelative(root, absolute);
      final bool atRoot = p.equals(absolute, p.normalize(p.absolute(root)));
      if (relative == null && !atRoot) {
        throw FormatException('path outside root: $scope');
      }
      if (FileSystemEntity.typeSync(absolute) ==
          FileSystemEntityType.notFound) {
        throw FormatException('scope does not exist: $scope');
      }
      if (atRoot || relative!.isEmpty) {
        includesRoot = true;
        continue;
      }
      if (relative
          .split('/')
          .any((String segment) => segment.startsWith('.'))) {
        throw FormatException(
          'hidden paths are not valid quality scopes: $scope',
        );
      }
      if (!FileSystemEntity.isDirectorySync(absolute) &&
          (!isDartSource(relative) || !_inLib(relative))) {
        throw FormatException('not a handwritten Dart source: $scope');
      }
      scopes.add((scope, relative));
    }
    final List<String>? wholeRoot = includesRoot
        ? _dartFiles(root).toList()
        : null;
    if (wholeRoot != null) {
      targets.addAll(wholeRoot);
    } else {
      for (final (String scope, String relative) in scopes) {
        final String absolute = p.join(root, relative);
        if (FileSystemEntity.isDirectorySync(absolute)) {
          targets.addAll(_dartFiles(absolute, prefix: relative));
        } else if (File(absolute).existsSync() &&
            isDartSource(relative) &&
            _inLib(relative)) {
          targets.add(relative);
        } else {
          throw FormatException('not a handwritten Dart source: $scope');
        }
      }
    }
    final bool needsWorkspace = selected.any(_crossFile.contains);
    for (final String path
        in needsWorkspace
            ? (wholeRoot ?? _dartFiles(root).toList())
            : targets) {
      sources[path] = File(p.join(root, path)).readAsStringSync();
    }
    Map<String, Object?> evidenceData = <String, Object?>{};
    if (evidence != null) {
      final String evidencePath = p.isAbsolute(evidence)
          ? evidence
          : p.join(root, evidence);
      final Object? decoded = jsonDecode(File(evidencePath).readAsStringSync());
      if (decoded is! Map<String, Object?>) {
        throw const FormatException('evidence must be a JSON object');
      }
      evidenceData = decoded;
    }
    final QualityContext context = QualityContext(
      sources,
      targets: targets,
      evidence: evidenceData,
    );
    if (targets.difference(sources.keys.toSet()).isNotEmpty) {
      throw const FormatException('quality targets are missing source files');
    }
    for (final String path in targets) {
      context.unit(path);
    }
    for (final String id in selected) {
      all[id]!(context);
    }
    context.findings.sort(
      (QualityFinding a, QualityFinding b) =>
          '${a.rule}\u0000${a.path}\u0000${a.line}\u0000${a.message}'.compareTo(
            '${b.rule}\u0000${b.path}\u0000${b.line}\u0000${b.message}',
          ),
    );
    for (final QualityFinding finding in context.findings) {
      out.writeln(
        '${finding.rule}: ${finding.path}:${finding.line}: ${finding.message}',
      );
    }
    for (final String id in context.missing.keys.toList()..sort()) {
      out.writeln('$id: missing evidence: ${context.missing[id]}');
    }
    return context.findings.isNotEmpty &&
                (fatalWarnings ||
                    context.findings.any(
                      (QualityFinding f) => _hard.contains(f.rule),
                    )) ||
            requireEvidence && context.missing.isNotEmpty
        ? 1
        : 0;
  } on FormatException catch (error) {
    err.writeln(error.message);
    return 2;
  } on FileSystemException catch (error) {
    err.writeln(error.message);
    return 2;
  }
}

const Set<String> _crossFile = <String>{
  'dependency-cycles',
  'duplication',
  'dead-code',
  'weighted-methods',
  'cohesion',
  'dependency-fan-out',
  'inheritance-depth',
  'hidden-dependencies',
};

const Set<String> _hard = <String>{
  'cyclomatic-complexity',
  'cognitive-complexity',
  'nesting-depth',
  'boolean-complexity',
  'dependency-cycles',
  'duplication',
  'hidden-dependencies',
  'crap',
  'branch-coverage',
  'mutation-score',
  'benchmark-coverage',
};

Iterable<String> _dartFiles(String root, {String prefix = ''}) sync* {
  final Directory dir = Directory(root);
  if (!dir.existsSync()) {
    return;
  }
  for (final FileSystemEntity entity in dir.listSync(followLinks: false)) {
    final String name = p.basename(entity.path);
    if (entity is Directory) {
      final String relativeDirectory = p.posix.join(prefix, name);
      if (name.startsWith('.') ||
          !_inLib(relativeDirectory) && (name == 'build' || name == 'test')) {
        continue;
      }
      yield* _dartFiles(entity.path, prefix: relativeDirectory);
      continue;
    }
    if (entity is! File) {
      continue;
    }
    final String path = p.posix.join(prefix, name);
    if (isDartSource(path) && _inLib(path)) {
      yield path;
    }
  }
}

bool _inLib(String path) => path.split('/').contains('lib');
