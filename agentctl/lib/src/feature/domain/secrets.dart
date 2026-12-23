import 'dart:convert';
import 'dart:io';

import 'package:agentctl/src/chain/domain/ledger.dart';
import 'package:agentctl/src/core/failure.dart';
import 'package:agentctl/src/core/failure_bridge.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/feature/domain/local_env.dart' show tlsDir;
import 'package:agentctl/src/github/domain/entities/github_entities.dart';
import 'package:agentctl/src/github/domain/repositories/git_hub_repository_interface.dart';
import 'package:agentctl/src/workspace/domain/file_store.dart';
import 'package:agentctl/src/workspace/domain/host_profile.dart';
import 'package:agentctl/src/workspace/domain/shell.dart' show ProcResult;
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:fpdart/fpdart.dart';
import 'package:path/path.dart' as p;
import 'package:toml/toml.dart';

part 'secrets_redacting.dart';

typedef SecretExport = ProcResult Function(
  List<String> args,
  String workingDirectory,
);

typedef _VaultRead = ({List<(String, String)> values, String? warning});

/// ponytail: Values of non-secret keys (URLs, flags, limits) are not scanned,
/// since scanning them would halt ordinary work.
final RegExp _secretKey = RegExp(
  'KEY|SECRET|TOKEN|PASSWORD|PASS|DSN|PRIVATE|CREDENTIAL',
  caseSensitive: false,
);

/// ponytail: Secret values shorter than `minSecretLength` are not redacted, as
/// such short values occur in ordinary text.
const int minSecretLength = 12;

const int _minPemLine = 40;

/// ponytail: Finds secrets only verbatim in text; an encoded or split value
/// gets through.
/// ponytail: A vault value that changed without a manifest change is not picked
/// up until the manifest changes or the next run.
class SecretSet {
  SecretSet._(
    this._ws,
    this._environment,
    this._export,
    this._manifest,
    this._stamp,
    this._values,
    this.warning,
  );

  factory SecretSet.load(
    Workspace ws, {
    required Map<String, String> environment,
    SecretExport? export,
  }) {
    final SecretExport run = export ?? _runSecretspec;
    final String? manifest = _manifestPath(ws);
    final String? stamp = _stampOf(ws, manifest);
    final _VaultRead vault = _readVault(ws, run, manifest);
    final Set<(String, String)> values = <(String, String)>{
      ..._tlsValues(ws),
      for (final MapEntry<String, String> e in environment.entries)
        if ((e.key.startsWith('ANTHROPIC_') || e.key.startsWith('CLAUDE_')) &&
            _secretKey.hasMatch(e.key) &&
            e.value.length >= minSecretLength)
          (e.key, e.value),
      ...vault.values,
    };
    return SecretSet._(
      ws,
      environment,
      run,
      manifest,
      stamp,
      values.toList()..sort(
        ((String, String) a, (String, String) b) =>
            b.$2.length.compareTo(a.$2.length),
      ),
      vault.warning,
    );
  }

  final Workspace _ws;
  final Map<String, String> _environment;
  final SecretExport _export;
  final String? _manifest;
  final String? _stamp;
  final List<(String, String)> _values;

  /// Set when secretspec could not supply the vault values; never holds a value.
  final String? warning;

  bool get isEmpty => _values.isEmpty;

  SecretSet refreshed() {
    if (_stampOf(_ws, _manifest) == _stamp) {
      return this;
    }
    return SecretSet.load(_ws, environment: _environment, export: _export);
  }

  List<String> find(String text) => <String>{
    for (final (String name, String value) in _values)
      if (text.contains(value)) name,
  }.toList()..sort();

  String redact(String text) {
    String out = text;
    for (final (String name, String value) in _values) {
      out = out.replaceAll(value, '[redacted:$name]');
    }
    return out;
  }
}

String _readText(FileStore files, String path) => files
    .readBytes(path)
    .fold(
      (Failure f) => throw GateError(
        'cannot read $path for the secret scan: '
        '${f is FileSystemFailure ? f.reason : f.message}',
      ),
      (List<int> bytes) => utf8.decode(bytes, allowMalformed: true),
    );

Iterable<(String, String)> _tlsValues(Workspace ws) sync* {
  final String dir = ws.abs(tlsDir);
  if (tlsDir.isEmpty || !ws.files.exists(dir)) {
    return;
  }
  final List<FileEntry> entries = ws.files
      .list(dir, recursive: true, followLinks: false)
      .orThrow();
  for (final FileEntry e in entries) {
    if (e.type != EntryType.file) {
      continue;
    }
    final String text = _readText(ws.files, e.path);
    if (!text.contains('PRIVATE KEY')) {
      continue;
    }
    final String name = p.relative(e.path, from: dir);
    for (final String line in const LineSplitter().convert(text)) {
      final String body = line.trim();
      if (body.length >= _minPemLine &&
          RegExp(r'^[A-Za-z0-9+/=]+$').hasMatch(body)) {
        yield (name, body);
      }
    }
  }
}

String? _manifestPath(Workspace ws) {
  final String? name = HostProfile.current.secretsManifest;
  return name == null ? null : ws.abs(name);
}

String? _stampOf(Workspace ws, String? path) {
  if (path == null || !ws.files.exists(path)) {
    return null;
  }
  final EntryStat stat = ws.files.stat(path);
  return '${stat.modified.millisecondsSinceEpoch}:${stat.size}';
}

_VaultRead _readVault(Workspace ws, SecretExport run, String? manifest) {
  if (manifest == null || !ws.files.exists(manifest)) {
    return (values: const <(String, String)>[], warning: null);
  }
  final String profile = HostProfile.current.secretsProfile ?? 'dev';
  final Set<String> vaultOnly = _vaultOnlyKeys(
    _readText(ws.files, manifest),
    manifest,
    profile,
  );
  final ProcResult r;
  try {
    r = run(<String>[
      'export',
      '-P',
      profile,
      '--format',
      'json',
      '--reason',
      'agentctl: redact secrets from agent output',
    ], ws.root);
  } on ProcessException {
    return _degraded(profile, 'secretspec is not runnable');
  }
  if (!r.ok) {
    return _degraded(profile, 'secretspec export exited ${r.exitCode}');
  }
  final Map<String, String>? exported = _parseExport(r.stdout);
  if (exported == null) {
    return _degraded(profile, 'secretspec export printed no JSON object');
  }
  return (
    values: <(String, String)>[
      for (final MapEntry<String, String> e in exported.entries)
        if ((vaultOnly.contains(e.key) || _secretKey.hasMatch(e.key)) &&
            e.value.length >= minSecretLength)
          (e.key, e.value),
    ],
    warning: null,
  );
}

_VaultRead _degraded(String profile, String why) => (
  values: const <(String, String)>[],
  warning:
      'secretspec: cannot read profile $profile ($why); vault secrets are '
      'not redacted in this run',
);

Map<String, String>? _parseExport(String stdout) {
  final Object? decoded;
  try {
    decoded = jsonDecode(stdout);
  } on FormatException {
    return null;
  }
  if (decoded is! Map<String, dynamic>) {
    return null;
  }
  final Map<String, String> out = <String, String>{};
  for (final MapEntry<String, dynamic> e in decoded.entries) {
    final Object? v = e.value;
    if (v is! String) {
      return null;
    }
    out[e.key] = v;
  }
  return out;
}

Set<String> _vaultOnlyKeys(String text, String manifest, String profile) {
  final Map<String, dynamic> doc;
  try {
    doc = TomlDocument.parse(text).toMap();
  } on Exception catch (e) {
    throw GateError('cannot parse $manifest for the secret scan: $e');
  }
  final Object? profiles = doc['profiles'];
  final Map<String, dynamic> all = profiles is Map<String, dynamic>
      ? profiles
      : <String, dynamic>{};
  final Map<String, dynamic> base = _keysOf(all, 'default');
  final Map<String, dynamic> active = _keysOf(all, profile);
  return <String>{
    for (final String key in <String>{...base.keys, ...active.keys})
      if (!_givesDefault(base, key) && !_givesDefault(active, key)) key,
  };
}

Map<String, dynamic> _keysOf(Map<String, dynamic> profiles, String name) {
  final Object? v = profiles[name];
  return v is Map<String, dynamic> ? v : <String, dynamic>{};
}

bool _givesDefault(Map<String, dynamic> keys, String key) {
  final Object? entry = keys[key];
  return entry is Map && entry.containsKey('default');
}

/// ponytail: The export has no timeout, since `Process.runSync` offers none; a
/// provider that blocks on input outside `BW_NOINTERACTION` blocks the run.
ProcResult _runSecretspec(List<String> args, String workingDirectory) {
  final ProcessResult r = Process.runSync(
    'secretspec',
    args,
    workingDirectory: workingDirectory,
    runInShell: Platform.isWindows,
    environment: const <String, String>{'BW_NOINTERACTION': 'true'},
    stdoutEncoding: utf8,
    stderrEncoding: utf8,
  );
  return ProcResult(r.exitCode, r.stdout as String, r.stderr as String);
}
