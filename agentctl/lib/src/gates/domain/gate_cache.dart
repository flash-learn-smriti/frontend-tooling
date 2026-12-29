import 'dart:convert';

import 'package:agentctl/src/core/failure_bridge.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/workspace/domain/entities/git_entities.dart';
import 'package:agentctl/src/workspace/domain/file_store.dart';
import 'package:agentctl/src/workspace/domain/host_profile.dart';
import 'package:agentctl/src/workspace/domain/repositories/git_repository_interface.dart';
import 'package:agentctl/src/workspace/domain/state_file.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;
import 'package:yaml/yaml.dart';

List<String> get _sharedInputs {
  final HostProfile host = HostProfile.current;
  return <String>[
    'pubspec.yaml',
    'pubspec.lock',
    'analysis_options.yaml',
    ...host.assetDirs,
    if (!p.isAbsolute(host.agentctlDir)) host.agentctlPath('config.yaml'),
  ];
}

List<String> dependencyClosure(Workspace ws, String packageDir) {
  final Map<String, String> dirByName = _memberDirsByName(ws);
  final Set<String> seen = <String>{};
  final List<String> pending = <String>[packageDir];
  while (pending.isNotEmpty) {
    final YamlMap? spec = _pubspec(ws, pending.removeLast());
    if (spec == null) {
      continue;
    }
    for (final String dir in _declaredDirs(spec, dirByName)) {
      if (dir != packageDir && seen.add(dir)) {
        pending.add(dir);
      }
    }
  }
  return seen.toList()..sort();
}

Map<String, String> _memberDirsByName(Workspace ws) {
  final Map<String, String> dirByName = <String, String>{};
  for (final String dir in ws.members()) {
    final Object? name = _pubspec(ws, dir)?['name'];
    if (name is String) {
      dirByName[name] = dir;
    }
  }
  return dirByName;
}

List<String> _declaredDirs(YamlMap spec, Map<String, String> dirByName) {
  final List<String> dirs = <String>[];
  for (final String section in <String>['dependencies', 'dev_dependencies']) {
    final Object? deps = spec[section];
    if (deps is! YamlMap) {
      continue;
    }
    for (final Object? name in deps.keys) {
      final String? dir = dirByName['$name'];
      if (dir != null) {
        dirs.add(dir);
      }
    }
  }
  return dirs;
}

YamlMap? _pubspec(Workspace ws, String dir) {
  if (!ws.exists('$dir/pubspec.yaml')) {
    return null;
  }
  try {
    final Object? yaml = loadYaml(ws.read('$dir/pubspec.yaml'));
    return yaml is YamlMap ? yaml : null;
  } on YamlException {
    return null;
  }
}

Future<String> inputHash(
  Workspace ws,
  GitRepositoryInterface git,
  String packageDir, {
  Map<String, String>? fileHashes,
}) async {
  final Map<String, String> memo = fileHashes ?? <String, String>{};
  final List<String> listed = await git.listFiles(<String>[
    packageDir,
    ...dependencyClosure(ws, packageDir),
    ..._sharedInputs,
  ]).orThrow();
  final List<String> files = _inputPaths(
    listed,
    (String f) => ws.files.exists(ws.abs(f)),
  );
  for (final String f in files) {
    memo[f] ??= sha256
        .convert(ws.files.readBytes(ws.abs(f)).orThrow())
        .toString();
  }
  return sha256OfText(_manifest(files, memo));
}

List<String> _inputPaths(
  List<String> listed,
  bool Function(String path) exists,
) => <String>{
  for (final String f in listed)
    if (!isGateIgnored(f) && !f.contains('.dart_tool/') && exists(f)) f,
}.toList()..sort();

String _manifest(List<String> files, Map<String, String> hashes) {
  final StringBuffer lines = StringBuffer();
  for (final String f in files) {
    lines.write('$f\x00${hashes[f]}\n');
  }
  return lines.toString();
}

class CacheEntry {
  const CacheEntry(this.hash, {this.coverage = false, this.lcov});

  final String hash;

  final bool coverage;

  final String? lcov;

  Map<String, Object?> toJson() => <String, Object?>{
    'hash': hash,
    'coverage': coverage,
    if (lcov != null) 'lcov': lcov,
  };
}

class GateCache {
  GateCache(this.dir, this.chain, {required this.files}) {
    if (!RegExp(r'^[A-Za-z0-9_-]+$').hasMatch(chain)) {
      throw GateError('cache: "$chain" is not a chain tag');
    }
  }

  final String dir;
  final String chain;
  final FileStore files;

  String get _file => p.join(dir, '$chain.json');

  Map<String, CacheEntry> load() {
    try {
      final Object? json = jsonDecode(files.read(_file).getOrElse((_) => ''));
      final Map<Object?, Object?> map = json! as Map<Object?, Object?>;
      return <String, CacheEntry>{
        for (final MapEntry<Object?, Object?> entry in map.entries)
          '${entry.key}': CacheEntry(
            (entry.value! as Map<Object?, Object?>)['hash']! as String,
            coverage:
                (entry.value! as Map<Object?, Object?>)['coverage'] == true,
            lcov: (entry.value! as Map<Object?, Object?>)['lcov'] as String?,
          ),
      };
    } on Object {
      return <String, CacheEntry>{};
    }
  }

  void save(Map<String, CacheEntry> entries) => writeAtomic(
    _file,
    jsonEncode(<String, Map<String, Object?>>{
      for (final MapEntry<String, CacheEntry> e in entries.entries)
        e.key: e.value.toJson(),
    }),
    files: files,
  );

  String? readLcov(CacheEntry entry) {
    final String? rel = entry.lcov;
    if (rel == null) {
      return null;
    }
    final String path = p.normalize(p.join(dir, rel));
    if (!p.isWithin(dir, path)) {
      return null;
    }
    if (!files.exists(path)) {
      return null;
    }
    return files.read(path).toNullable();
  }

  String storeLcov(String packageDir, String lcov) {
    final String rel = p.join(chain, '${packageDir.replaceAll('/', '_')}.lcov');
    files.write(p.join(dir, rel), lcov).orThrow();
    return rel;
  }
}
