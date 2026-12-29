import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:ws_runner/src/io/io_host_files.dart';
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
import 'package:ws_runner/src/workspace/host_files.dart';
import 'package:yaml/yaml.dart';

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
  try {
    final (Set<String> targets, List<String>? wholeRoot) = _selectTargets(
      root,
      files,
      hostFiles,
    );
    final Map<String, String> sources = _readSources(
      root,
      targets,
      wholeRoot,
      selected,
      hostFiles,
    );
    final QualityContext context = QualityContext(
      sources,
      targets: targets,
      packageName: (String dir) => _packageName(root, dir, hostFiles),
      isSource: (String path) => _isScannedSource(root, path, hostFiles),
      evidence: _readEvidence(root, evidence, hostFiles),
    );
    if (targets.difference(sources.keys.toSet()).isNotEmpty) {
      throw const FormatException('quality targets are missing source files');
    }
    for (final String path in targets) {
      context.unit(path);
    }
    final List<String> incomplete = await _runRules(selected, all, context);
    _writeFindings(out, context);
    if (incomplete.isNotEmpty) {
      incomplete.forEach(err.writeln);
      return 2;
    }
    return _exitCode(
      context,
      fatalWarnings: fatalWarnings,
      requireEvidence: requireEvidence,
    );
  } on FormatException catch (error) {
    err.writeln(error.message);
    return 2;
  } on FileSystemException catch (error) {
    err.writeln(error.message);
    return 2;
  }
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
      for (final String path in _dartFiles(
        root,
        hostFiles: hostFiles,
        allSources: true,
      ))
        path: !_inLib(path) || _excludedCollectionPath(path),
    };

Map<String, String> _readSources(
  String root,
  Set<String> targets,
  List<String>? wholeRoot,
  List<String> selected,
  HostFiles hostFiles,
) {
  final bool needsWorkspace = selected.any(_crossFile.contains);
  final Map<String, String> sources = <String, String>{};
  for (final String path
      in needsWorkspace
          ? (wholeRoot ?? _dartFiles(root, hostFiles: hostFiles).toList())
          : targets) {
    sources[path] = hostFiles.file(p.join(root, path)).readAsStringSync();
  }
  return sources;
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

Future<List<String>> _runRules(
  List<String> selected,
  Map<String, _RuleCheck> all,
  QualityContext context,
) async {
  final List<String> incomplete = <String>[];
  for (final String id in selected) {
    try {
      await all[id]!(context);
    } on FormatException catch (error) {
      incomplete.add(error.message);
    }
  }
  return incomplete;
}

void _writeFindings(StringSink out, QualityContext context) {
  context.findings.sort(_compareFindings);
  for (final QualityFinding finding in context.findings) {
    out.writeln(
      '${finding.rule}: ${finding.path}:${finding.line}: ${finding.message}',
    );
  }
  for (final String id in context.missing.keys.toList()..sort()) {
    out.writeln('$id: missing evidence: ${context.missing[id]}');
  }
}

int _exitCode(
  QualityContext context, {
  required bool fatalWarnings,
  required bool requireEvidence,
}) {
  final bool hasFatalFinding =
      context.findings.isNotEmpty &&
      (fatalWarnings ||
          context.findings.any((QualityFinding f) => _hard.contains(f.rule)));
  final bool hasRequiredMissingEvidence =
      requireEvidence && context.missing.isNotEmpty;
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

String? _packageName(String root, String directory, HostFiles hostFiles) {
  final File file = hostFiles.file(p.join(root, directory, 'pubspec.yaml'));
  if (!file.existsSync()) {
    return null;
  }
  try {
    final Object? spec = loadYaml(file.readAsStringSync());
    final Object? name = spec is YamlMap ? spec['name'] : null;
    return name is String ? name : null;
  } on YamlException catch (error) {
    throw FormatException('Invalid ${file.path}: ${error.message}');
  }
}

(Set<String>, List<String>?) _selectTargets(
  String root,
  List<String> files,
  HostFiles hostFiles,
) {
  final Set<String> targets = <String>{};
  bool includesRoot = files.isEmpty;
  String? rootScope;
  final List<(String, String)> scopes = <(String, String)>[];
  for (final String scope in files) {
    final (String, String?) validated = _validateScope(root, scope, hostFiles);
    if (validated.$2 == null) {
      includesRoot = true;
      rootScope ??= scope;
    } else {
      scopes.add((scope, validated.$2!));
    }
  }
  final List<String>? wholeRoot = includesRoot
      ? _dartFiles(root, hostFiles: hostFiles).toList()
      : null;
  if (wholeRoot != null) {
    _requireTargets(wholeRoot, rootScope);
    targets.addAll(wholeRoot);
  } else {
    for (final (String scope, String relative) in scopes) {
      targets.addAll(_targetsForScope(root, scope, relative, hostFiles));
    }
  }
  return (targets, wholeRoot);
}

void _requireTargets(List<String> selected, String? scope) {
  if (selected.isEmpty && scope != null) {
    throw FormatException('scope selects no handwritten Dart sources: $scope');
  }
}

(String, String?) _validateScope(
  String root,
  String scope,
  HostFiles hostFiles,
) {
  final String absolute = p.normalize(
    p.isAbsolute(scope) ? scope : p.join(root, scope),
  );
  final String? relative = rootRelative(root, absolute, files: hostFiles);
  final bool atRoot = p.equals(absolute, p.normalize(p.absolute(root)));
  if (relative == null && !atRoot) {
    throw FormatException('path outside root: $scope');
  }
  if (FileSystemEntity.typeSync(absolute) == FileSystemEntityType.notFound) {
    throw FormatException('scope does not exist: $scope');
  }
  if (atRoot || relative!.isEmpty) {
    return (absolute, null);
  }
  _checkWithinRoot(root, absolute, scope, hostFiles);
  _checkNoHiddenSegments(relative, scope);
  _checkHandwrittenScope(absolute, relative, scope);
  return (absolute, relative);
}

void _checkWithinRoot(
  String root,
  String absolute,
  String scope,
  HostFiles hostFiles,
) {
  if (!p.isWithin(
    hostFiles.directory(root).resolveSymbolicLinksSync(),
    hostFiles.file(absolute).resolveSymbolicLinksSync(),
  )) {
    throw FormatException('path outside root: $scope');
  }
}

void _checkNoHiddenSegments(String relative, String scope) {
  if (relative.split('/').any((String segment) => segment.startsWith('.'))) {
    throw FormatException('hidden paths are not valid quality scopes: $scope');
  }
}

void _checkHandwrittenScope(String absolute, String relative, String scope) {
  if (FileSystemEntity.isDirectorySync(absolute)) {
    return;
  }
  if (!isDartSource(relative) ||
      !_inLib(relative) ||
      _excludedCollectionPath(relative)) {
    throw FormatException('not a handwritten Dart source: $scope');
  }
}

Set<String> _targetsForScope(
  String root,
  String scope,
  String relative,
  HostFiles hostFiles,
) {
  final String absolute = p.join(root, relative);
  if (FileSystemEntity.isDirectorySync(absolute)) {
    if (_excludedCollectionPath(relative)) {
      return <String>{};
    }
    final List<String> found = _dartFiles(
      absolute,
      hostFiles: hostFiles,
      prefix: relative,
    ).toList();
    _requireTargets(found, scope);
    return found.toSet();
  }
  if (hostFiles.file(absolute).existsSync() &&
      isDartSource(relative) &&
      _inLib(relative) &&
      !_excludedCollectionPath(relative)) {
    return <String>{relative};
  }
  throw FormatException('not a handwritten Dart source: $scope');
}

const Set<String> _crossFile = <String>{
  'dependency-cycles',
  'duplication',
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
  'dead-code',
  'dependency-cycles',
  'duplication',
  'hidden-dependencies',
  'crap',
  'branch-coverage',
  'mutation-score',
  'benchmark-coverage',
};

Iterable<String> _dartFiles(
  String root, {
  required HostFiles hostFiles,
  String prefix = '',
  bool allSources = false,
}) sync* {
  final Directory dir = hostFiles.directory(root);
  if (!dir.existsSync()) {
    throw FormatException('quality directory does not exist: $root');
  }
  for (final FileSystemEntity entity in dir.listSync(followLinks: false)) {
    final String name = p.basename(entity.path);
    if (name.startsWith('.')) {
      continue;
    }
    if (entity is Directory) {
      final String relativeDirectory = p.posix.join(prefix, name);
      if (_skipDirectory(name, relativeDirectory, allSources)) {
        continue;
      }
      yield* _dartFiles(
        entity.path,
        hostFiles: hostFiles,
        prefix: relativeDirectory,
        allSources: allSources,
      );
      continue;
    }
    if (entity is! File) {
      continue;
    }
    final String path = p.posix.join(prefix, name);
    if (_includeFile(path, allSources)) {
      yield path;
    }
  }
}

bool _skipDirectory(String name, String path, bool allSources) => allSources
    ? name == 'build' && !_inLib(path)
    : _excludedCollectionPath(path);

bool _includeFile(String path, bool allSources) =>
    allSources ? path.endsWith('.dart') : isDartSource(path) && _inLib(path);

bool _isScannedSource(String root, String path, HostFiles hostFiles) =>
    p.posix.isRelative(path) &&
    p.posix.normalize(path) == path &&
    !path.split('/').any((String segment) => segment.startsWith('.')) &&
    !_excludedCollectionPath(path) &&
    _includeFile(path, false) &&
    hostFiles.file(p.join(root, path)).existsSync();

bool _inLib(String path) => path.split('/').contains('lib');

bool _excludedCollectionPath(String path) {
  final List<String> segments = path.split('/');
  final int libIndex = segments.indexOf('lib');
  return segments.asMap().entries.any(
    (MapEntry<int, String> entry) =>
        (entry.value == 'build' || entry.value == 'test') &&
        (libIndex == -1 || entry.key < libIndex),
  );
}
