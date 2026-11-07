import 'dart:convert';

import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/workspace/domain/file_store.dart';
import 'package:path/path.dart' as p;

import '../../core/failure_bridge.dart';
import '../../workspace/domain/workspace.dart';
import '../domain/local_env.dart';

/// Copies [from]'s `.env.dev` and [tlsDir] into the worktree [to], replacing
/// what is there, so it bakes and serves what the developer's checkout does.
/// Without a `.env.dev` in [from] it falls back to [writeDummyEnv]. Returns
/// one line per thing written, for `say`.
List<String> copyLocalEnv(Workspace from, Workspace to) {
  const env = '$envDir/.env.dev';
  final done = <String>[];
  if (from.exists(env)) {
    to.write(env, from.read(env));
    done.add('$env from ${from.root}');
  } else if (writeDummyEnv(to)) {
    done.add('$env from .env.example (dummy values: ${from.root} has none)');
  }
  if (from.exists(tlsDir)) {
    copyDir(from.files, from.abs(tlsDir), to.abs(tlsDir));
    done.add('$tlsDir from ${from.root}');
  }
  return done;
}

/// Writes [dummyEnv] to `.env.dev` unless it already exists (a real one is
/// never overwritten) or there is no `.env.example`. True when it wrote.
bool writeDummyEnv(Workspace ws) {
  const example = '$envDir/.env.example';
  const target = '$envDir/.env.dev';
  if (!ws.exists(example) || ws.exists(target)) return false;
  ws.write(
    target,
    dummyEnv(
      ws.read(example),
      ws.read('packages/core/lib/src/config/env/env.dart'),
    ),
  );
  return true;
}

void copyDir(FileStore files, String from, String to) {
  for (final e in files.list(from, recursive: true).orThrow()) {
    if (e.type != EntryType.file) continue;
    files.copy(e.path, p.join(to, p.relative(e.path, from: from))).orThrow();
  }
}

/// Which env keys the bake has, without printing a single value: the env
/// file name, then per key whether the env file sets it and its length.
GateResult envCheck(Workspace ws) {
  final envDart = ws.read('packages/core/lib/src/config/env/env.dart');
  final file =
      RegExp(r"@Envied\(\s*path:\s*'([^']+)'").firstMatch(envDart)?[1] ??
      'env/.env.dev';
  final envName = RegExp(r'\.env\.(\w+)$').firstMatch(file)?[1] ?? '?';
  final keys = [
    for (final m in RegExp(r"varName:\s*'(\w+)'").allMatches(envDart)) m[1]!,
  ];
  final path = 'packages/core/$file';
  final values = <String, String>{};
  final envText = ws.files.read(ws.abs(path)).toNullable();
  if (envText != null) {
    for (final line in const LineSplitter().convert(envText)) {
      final m = RegExp(r'^\s*([A-Z0-9_]+)\s*=\s*(.*)$').firstMatch(line);
      if (m != null) values[m[1]!] = m[2]!.trim();
    }
  }
  final generated = ws.files.read(ws.abs(envGenerated)).getOrElse((_) => '');
  final rows = [
    for (final k in keys)
      '$k: ${values.containsKey(k) ? (values[k]!.isEmpty ? 'empty' : 'set, ${values[k]!.length} chars') : 'not in $file (default)'}',
  ];
  final missing = [
    for (final k in keys)
      if (!values.containsKey(k)) k,
  ];
  return GateResult(
    'env-check',
    ok: envText != null && generated.contains('class _Env'),
    summary:
        'ENV=$envName · $path ${envText != null ? 'exists' : 'MISSING'} · '
        'env.g.dart ${generated.contains('class _Env') ? 'generated' : 'MISSING — run just codegen'}',
    data: {'env': envName, 'keys': rows, 'defaulted': missing},
  );
}
