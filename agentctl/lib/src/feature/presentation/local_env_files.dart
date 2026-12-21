import 'dart:convert';

import 'package:agentctl/src/core/failure_bridge.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/feature/domain/local_env.dart';
import 'package:agentctl/src/workspace/domain/file_store.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:path/path.dart' as p;

List<String> copyLocalEnv(Workspace from, Workspace to) {
  if (!hasEnvFiles) {
    return const <String>[];
  }
  final String env = '$envDir/.env.dev';
  final List<String> done = <String>[];
  if (from.exists(env)) {
    to.write(env, from.read(env));
    done.add('$env from ${from.root}');
  } else if (writeDummyEnv(to)) {
    done.add('$env from .env.example (dummy values: ${from.root} has none)');
  }
  if (tlsDir.isNotEmpty && from.exists(tlsDir)) {
    copyDir(from.files, from.abs(tlsDir), to.abs(tlsDir));
    done.add('$tlsDir from ${from.root}');
  }
  return done;
}

bool writeDummyEnv(Workspace ws) {
  final String example = '$envDir/.env.example';
  final String target = '$envDir/.env.dev';
  if (!hasEnvFiles || !ws.exists(example) || ws.exists(target)) {
    return false;
  }
  ws.write(target, dummyEnv(ws.read(example), ws.read(envSource)));
  return true;
}

void copyDir(FileStore files, String from, String to) {
  for (final FileEntry e in files.list(from, recursive: true).orThrow()) {
    if (e.type != EntryType.file) {
      continue;
    }
    files.copy(e.path, p.join(to, p.relative(e.path, from: from))).orThrow();
  }
}

GateResult envCheck(Workspace ws) {
  if (!hasEnvFiles) {
    return GateResult(
      'env-check',
      ok: true,
      summary: 'this host declares no env files (agentctl.env in tooling.yaml)',
    );
  }
  final String envDart = ws.read(envSource);
  final String generated = ws.files
      .read(ws.abs(envGenerated))
      .getOrElse((_) => '');
  final String file =
      RegExp(
        r'^// generated_from: (\S+)',
        multiLine: true,
      ).firstMatch(generated)?[1] ??
      RegExp(r"@Envied\(\s*path:\s*'([^']+)'").firstMatch(envDart)?[1] ??
      'env/.env.dev';
  final String envName = RegExp(r'\.env\.(\w+)$').firstMatch(file)?[1] ?? '?';
  final List<String> keys = <String>[
    for (final RegExpMatch m in RegExp(
      r"varName:\s*'(\w+)'",
    ).allMatches(envDart))
      m[1]!,
  ];
  final String path = '${p.posix.dirname(envDir)}/$file';
  final Map<String, String> values = <String, String>{};
  final String? envText = ws.files.read(ws.abs(path)).toNullable();
  if (envText != null) {
    for (final String line in const LineSplitter().convert(envText)) {
      final RegExpMatch? m = RegExp(r'^\s*([A-Z0-9_]+)\s*=\s*(.*)$')
          .firstMatch(line);
      if (m != null) {
        values[m[1]!] = m[2]!.trim();
      }
    }
  }
  final Map<String, String> baked = _bakedValues(envDart, generated);
  final List<String> stale = <String>[
    for (final String k in keys)
      if (values.containsKey(k) &&
          baked.containsKey(k) &&
          baked[k] != _unquote(values[k]!))
        k,
  ];
  final bool isGenerated = generated.contains('class _Env');
  final List<String> rows = <String>[
    for (final String k in keys)
      '$k: ${values.containsKey(k) ? (values[k]!.isEmpty ? 'empty' : 'set, ${values[k]!.length} chars') : 'not in $file (default)'}',
  ];
  final List<String> missing = <String>[
    for (final String k in keys)
      if (!values.containsKey(k)) k,
  ];
  return GateResult(
    'env-check',
    ok: envText != null && isGenerated && stale.isEmpty,
    summary:
        'ENV=$envName · $path ${envText != null ? 'exists' : 'MISSING'} · '
        'env.g.dart ${!isGenerated
            ? 'MISSING — run just codegen'
            : stale.isEmpty
            ? 'generated'
            : 'STALE (${stale.join(', ')}) — run just codegen'}',
    data: <String, Object?>{
      'env': envName,
      'keys': rows,
      'defaulted': missing,
      'stale': stale,
    },
  );
}

/// ponytail: Fields that envied obfuscates have no literal value, so they are
/// left out of the baked values.
Map<String, String> _bakedValues(String envDart, String generated) {
  final Map<String, String> literals = <String, String>{
    for (final RegExpMatch m in RegExp(
      r'static const \w+ (\w+) = (.+);',
    ).allMatches(generated))
      m[1]!: m[2]!.trim(),
  };
  return <String, String>{
    for (final RegExpMatch m in RegExp(
      r"@EnviedField\([^)]*varName:\s*'(\w+)'[^)]*\)\s*static\s+const\s+\w+\s+(\w+)",
    ).allMatches(envDart))
      if (literals[m[2]!] case final String literal?)
        m[1]!: _dartLiteral(literal),
  };
}

String _unquote(String v) =>
    v.length >= 2 && (v[0] == '"' || v[0] == "'") && v[v.length - 1] == v[0]
    ? v.substring(1, v.length - 1)
    : v;

String _dartLiteral(String literal) => literal.startsWith("'")
    ? _unquote(literal)
          .replaceAll(r"\'", "'")
          .replaceAll(r'\$', r'$')
          .replaceAll(r'\\', r'\')
    : literal;
