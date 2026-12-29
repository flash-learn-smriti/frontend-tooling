import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:ws_runner/src/lint/lib_sources.dart';
import 'package:ws_runner/src/workspace/host_files.dart';
import 'package:yaml/yaml.dart';

String? packageNameOf(String root, String directory, HostFiles hostFiles) {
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

(Set<String>, List<String>?) selectQualityTargets(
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
      ? dartFilesUnder(root, hostFiles: hostFiles).toList()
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
      !inLib(relative) ||
      excludedCollectionPath(relative)) {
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
    if (excludedCollectionPath(relative)) {
      return <String>{};
    }
    final List<String> found = dartFilesUnder(
      absolute,
      hostFiles: hostFiles,
      prefix: relative,
    ).toList();
    _requireTargets(found, scope);
    return found.toSet();
  }
  if (hostFiles.file(absolute).existsSync() &&
      isDartSource(relative) &&
      inLib(relative) &&
      !excludedCollectionPath(relative)) {
    return <String>{relative};
  }
  throw FormatException('not a handwritten Dart source: $scope');
}

Iterable<String> dartFilesUnder(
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
      yield* dartFilesUnder(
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

bool _skipDirectory(String name, String path, bool allSources) =>
    allSources ? name == 'build' && !inLib(path) : excludedCollectionPath(path);

bool _includeFile(String path, bool allSources) =>
    allSources ? path.endsWith('.dart') : isDartSource(path) && inLib(path);

bool isScannedSource(String root, String path, HostFiles hostFiles) =>
    p.posix.isRelative(path) &&
    p.posix.normalize(path) == path &&
    !path.split('/').any((String segment) => segment.startsWith('.')) &&
    !excludedCollectionPath(path) &&
    _includeFile(path, false) &&
    hostFiles.file(p.join(root, path)).existsSync();

bool inLib(String path) => path.split('/').contains('lib');

bool excludedCollectionPath(String path) {
  final List<String> segments = path.split('/');
  final int libIndex = segments.indexOf('lib');
  return segments.asMap().entries.any(
    (MapEntry<int, String> entry) =>
        (entry.value == 'build' || entry.value == 'test') &&
        (libIndex == -1 || entry.key < libIndex),
  );
}
