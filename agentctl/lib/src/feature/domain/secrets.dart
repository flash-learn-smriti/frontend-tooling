import 'dart:convert';

import 'package:agentctl/src/chain/domain/ledger.dart';
import 'package:agentctl/src/core/failure.dart';
import 'package:agentctl/src/core/failure_bridge.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/feature/domain/local_env.dart' show envDir, tlsDir;
import 'package:agentctl/src/feature/domain/local_env.dart' show hasEnvFiles;
import 'package:agentctl/src/github/domain/entities/github_entities.dart';
import 'package:agentctl/src/github/domain/repositories/git_hub_repository_interface.dart';
import 'package:agentctl/src/workspace/domain/file_store.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:fpdart/fpdart.dart';
import 'package:path/path.dart' as p;

part 'secrets_redacting.dart';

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
class SecretSet {
  SecretSet._(this._ws, this._environment, this._values, this._stamp);

  factory SecretSet.load(
    Workspace ws, {
    required Map<String, String> environment,
  }) {
    final Set<(String, String)> values = <(String, String)>{
      ..._envFileValues(ws),
      ..._tlsValues(ws),
      for (final MapEntry<String, String> e in environment.entries)
        if ((e.key.startsWith('ANTHROPIC_') || e.key.startsWith('CLAUDE_')) &&
            _secretKey.hasMatch(e.key) &&
            e.value.length >= minSecretLength)
          (e.key, e.value),
    };
    return SecretSet._(
      ws,
      environment,
      values.toList()..sort(
        ((String, String) a, (String, String) b) =>
            b.$2.length.compareTo(a.$2.length),
      ),
      _envStamp(ws),
    );
  }

  final Workspace _ws;
  final Map<String, String> _environment;
  final List<(String, String)> _values;
  final String? _stamp;

  bool get isEmpty => _values.isEmpty;

  SecretSet refreshed() => _envStamp(_ws) == _stamp
      ? this
      : SecretSet.load(_ws, environment: _environment);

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

String get _envPath => hasEnvFiles ? '$envDir/.env.dev' : '.env.dev';

String? _envStamp(Workspace ws) {
  final EntryStat stat = ws.files.stat(ws.abs(_envPath));
  return stat.type == EntryType.notFound
      ? null
      : '${stat.modified.microsecondsSinceEpoch}:${stat.size}';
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

Map<String, String> _parseEnv(String text) {
  final Map<String, String> out = <String, String>{};
  for (final String line in const LineSplitter().convert(text)) {
    final RegExpMatch? m = RegExp(
      r'^\s*(?:export\s+)?([A-Za-z0-9_]+)\s*=\s*(.*?)\s*$',
    ).firstMatch(line);
    if (m == null) {
      continue;
    }
    String value = m[2]!;
    final RegExpMatch? quoted = RegExp(r'''^(["'])(.*)\1$''').firstMatch(value);
    value = quoted != null
        ? quoted[2]!
        : value.replaceFirst(RegExp(r'\s+#.*$'), '');
    out[m[1]!] = value;
  }
  return out;
}

Iterable<(String, String)> _envFileValues(Workspace ws) sync* {
  final String file = ws.abs(_envPath);
  if (!ws.files.exists(file)) {
    return;
  }
  final String example = ws.abs('$envDir/.env.example');
  final Map<String, String> shipped = ws.files.exists(example)
      ? _parseEnv(_readText(ws.files, example))
      : const <String, String>{};
  for (final MapEntry<String, String> e in _parseEnv(
    _readText(ws.files, file),
  ).entries) {
    if (_secretKey.hasMatch(e.key) &&
        e.value.length >= minSecretLength &&
        e.value != shipped[e.key]) {
      yield (e.key, e.value);
    }
  }
}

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
