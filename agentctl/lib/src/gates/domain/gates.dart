import 'dart:convert';

import 'package:crypto/crypto.dart';

import '../../chain/domain/entities/budgets.dart' show Budgets;
import '../../workspace/domain/shell.dart';
import '../../workspace/domain/workspace.dart';
import 'sandbox_launcher.dart';

class GateOutcome {
  GateOutcome(this.exitCode, this.json, this.raw);

  final int exitCode;
  final Map<String, Object?> json;
  final String raw;

  /// The report's details, cut down for the next attempt's brief (see
  /// [reportEvidence]); set by the orchestrator after the gate runs.
  String evidence = '';

  bool get ok => exitCode == 0;

  /// The watchdog killed the gate for running past its limit.
  bool get timedOut => exitCode == ProcResult.timedOutCode;

  /// Exit 2: bad usage or an environment the gate can't run in.
  bool get broken => exitCode != 0 && exitCode != 1;
  String get summary => '${json['summary'] ?? json['error'] ?? tail(raw, 5)}';
  String? get report => json['report'] as String?;

  /// What no two runs of the same failure share: the report path and the
  /// gate name, what the orchestrator adds to the verdict, and how much of the
  /// run the cache answered.
  static const _volatileKeys = {
    'report',
    'gate',
    'agent_dispute',
    'agent_blocked',
    'agent_budget',
    'packages_run',
    'cached',
  };

  /// A hash of the verdict without its [_volatileKeys], keys sorted: two
  /// failures with the same fingerprint failed the same way.
  String get fingerprint {
    Object? canonical(Object? v) => switch (v) {
      Map() => {
        for (final k in v.keys.map((k) => '$k').toList()..sort())
          k: canonical(v[k]),
      },
      List() => [for (final e in v) canonical(e)],
      _ => v,
    };
    final stable = {
      for (final e in json.entries)
        if (!_volatileKeys.contains(e.key)) e.key: e.value,
    };
    return sha256
        .convert(utf8.encode(jsonEncode(canonical(stable))))
        .toString();
  }

  /// The compact form fed back to the next rung.
  String get feedback =>
      const JsonEncoder.withIndent('  ').convert(json..remove('gate'));
}

/// The [details] of a gate report as at most [maxLines] lines: the tail of
/// each entry, so a fresh agent gets the failing output without reading the
/// whole report.
String reportEvidence(
  Map<String, Object?> details, {
  int perEntry = 12,
  int maxLines = 40,
}) {
  final out = <String>[];
  for (final MapEntry(:key, :value) in details.entries) {
    if (out.length >= maxLines) break;
    final text = value is String
        ? value
        : const JsonEncoder.withIndent(' ').convert(value);
    final lines = [
      for (final l in text.trim().split('\n'))
        if (l.trim().isNotEmpty) l.length > 200 ? '${l.substring(0, 199)}…' : l,
    ];
    if (lines.isEmpty) continue;
    final shown = lines.length > perEntry
        ? lines.sublist(lines.length - perEntry)
        : lines;
    out
      ..add('# $key${shown.length < lines.length ? ' (tail)' : ''}')
      ..addAll(shown);
  }
  return (out.length > maxLines ? out.sublist(0, maxLines) : out).join('\n');
}

abstract interface class Gates {
  Future<GateOutcome> run(List<String> args, {bool device = false});
}

/// Runs `agentctl <gate> …` from the compiled binary inside the gate sandbox
/// ([launcher], over the snapshot of `sandbox/run.sh`): gates execute agent-written
/// tests.
class SandboxedGates implements Gates {
  SandboxedGates(
    this.ws, {
    required this.launcher,
    required this.bin,
    required this.env,
    this.budgets = const Budgets(),
  });

  final Workspace ws;
  final SandboxLauncher launcher;
  final String bin;

  /// `AGENT_SDK`, `AGENT_BIN_DIR`, … for the sandbox script.
  final Map<String, String> env;

  /// Where each gate's timeout comes from ([Budgets.gateTimeout]).
  final Budgets budgets;

  @override
  Future<GateOutcome> run(List<String> args, {bool device = false}) async {
    final r = await launcher.run(
      [bin, ...args],
      cwd: ws.root,
      env: env,
      timeout: budgets.gateTimeout(args.first, device: device),
    );
    Map<String, Object?> json = const {};
    for (final line in r.stdout.split('\n').reversed) {
      if (!line.startsWith('{')) continue;
      try {
        json = jsonDecode(line) as Map<String, Object?>;
        break;
      } on FormatException {
        continue;
      }
    }
    return GateOutcome(r.exitCode, {...json}, r.output);
  }
}
