import 'dart:convert';

import 'package:agentctl/src/core/failure_bridge.dart';
import 'package:agentctl/src/workspace/data/io_file_store.dart';
import 'package:agentctl/src/workspace/domain/file_store.dart';
import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;
import 'package:yaml/yaml.dart';

import 'git.dart';
import 'orchestrator/state_file.dart';
import 'result.dart';
import 'workspace.dart';

/// Inputs every package's tests may read besides its own and its workspace
/// dependencies': the lockfile and lint config, the app fonts golden tests
/// load, and agentctl's own config.
const _sharedInputs = [
  'pubspec.yaml',
  'pubspec.lock',
  'analysis_options.yaml',
  'apps/smriti/assets',
  'tool/agentctl/config.yaml',
];

/// The workspace packages [packageDir] depends on, transitively, through
/// `dependencies` and `dev_dependencies`; sorted, without [packageDir].
List<String> dependencyClosure(Workspace ws, String packageDir) {
  final dirByName = <String, String>{};
  for (final dir in ws.members()) {
    final name = _pubspec(ws, dir)?['name'];
    if (name is String) dirByName[name] = dir;
  }
  final seen = <String>{};
  final pending = [packageDir];
  while (pending.isNotEmpty) {
    final spec = _pubspec(ws, pending.removeLast());
    if (spec == null) continue;
    for (final section in ['dependencies', 'dev_dependencies']) {
      final deps = spec[section];
      if (deps is! YamlMap) continue;
      for (final name in deps.keys) {
        final dir = dirByName['$name'];
        if (dir != null && dir != packageDir && seen.add(dir)) {
          pending.add(dir);
        }
      }
    }
  }
  return seen.toList()..sort();
}

YamlMap? _pubspec(Workspace ws, String dir) {
  if (!ws.exists('$dir/pubspec.yaml')) return null;
  try {
    final yaml = loadYaml(ws.read('$dir/pubspec.yaml'));
    return yaml is YamlMap ? yaml : null;
  } on YamlException {
    return null;
  }
}

/// SHA-256 over the path and content of every file the tests of
/// [packageDir] can depend on: the package, the workspace packages it
/// depends on and the shared inputs. Untracked files count and ignored ones
/// don't; build output (`coverage/`, `.dart_tool/`) never does. Two trees
/// with the same hash run the same tests the same way, whatever commits they
/// sit on. [fileHashes] remembers each file's content hash across calls.
Future<String> inputHash(
  Workspace ws,
  String packageDir, {
  Map<String, String>? fileHashes,
}) async {
  final memo = fileHashes ?? {};
  final r = await ws.git([
    'ls-files',
    '-z',
    '--cached',
    '--others',
    '--exclude-standard',
    '--',
    packageDir,
    ...dependencyClosure(ws, packageDir),
    ..._sharedInputs,
  ]);
  if (!r.ok) throw GateError('git ls-files failed: ${r.stderr}');
  final files = {
    for (final f in r.stdout.split('\x00'))
      if (f.isNotEmpty &&
          !isGateIgnored(f) &&
          !f.contains('.dart_tool/') &&
          ws.files.exists(ws.abs(f)))
        f,
  }.toList()..sort();
  final lines = StringBuffer();
  for (final f in files) {
    final hash = memo[f] ??= sha256
        .convert(ws.files.readBytes(ws.abs(f)).orThrow())
        .toString();
    lines.write('$f\x00$hash\n');
  }
  return sha256OfText(lines.toString());
}

/// What the cache knows of one package that passed.
class CacheEntry {
  const CacheEntry(this.hash, {this.coverage = false, this.lcov});

  /// The [inputHash] the tests passed at.
  final String hash;

  /// Whether the run collected coverage, and [lcov] is its saved report.
  final bool coverage;

  /// The saved `lcov.info`, relative to the cache directory.
  final String? lcov;

  Map<String, Object?> toJson() => {
    'hash': hash,
    'coverage': coverage,
    if (lcov != null) 'lcov': lcov,
  };
}

/// Which packages' tests passed on which inputs, for one chain (`<dir>/<chain>.json`).
/// Only passes are stored, so a hit is always a real pass of the same inputs.
/// A file that is missing or damaged is an empty cache: the worst it costs is
/// a full run.
class GateCache {
  GateCache(this.dir, this.chain, {this.files = const IoFileStore()}) {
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
      final json = jsonDecode(files.read(_file).getOrElse((_) => ''));
      return {
        for (final MapEntry(:key, :value) in (json as Map).entries)
          '$key': CacheEntry(
            (value as Map)['hash'] as String,
            coverage: value['coverage'] == true,
            lcov: value['lcov'] as String?,
          ),
      };
    } on Object {
      return {};
    }
  }

  void save(Map<String, CacheEntry> entries) => writeAtomic(
    _file,
    jsonEncode({for (final e in entries.entries) e.key: e.value.toJson()}),
    files: files,
  );

  /// The saved report of [entry]; null when it has none, or the file is gone
  /// or not inside the cache.
  String? readLcov(CacheEntry entry) {
    final rel = entry.lcov;
    if (rel == null) return null;
    final path = p.normalize(p.join(dir, rel));
    if (!p.isWithin(dir, path)) return null;
    if (!files.exists(path)) return null;
    return files.read(path).toNullable();
  }

  /// Saves [lcov] for [packageDir]; returns the path to record in its entry.
  String storeLcov(String packageDir, String lcov) {
    final rel = p.join(chain, '${packageDir.replaceAll('/', '_')}.lcov');
    files.write(p.join(dir, rel), lcov).orThrow();
    return rel;
  }
}
