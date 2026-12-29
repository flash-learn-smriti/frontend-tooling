import 'dart:convert';

import 'package:agentctl/src/chain/domain/entities/budgets.dart' show Budgets;
import 'package:agentctl/src/gates/domain/sandbox_launcher.dart';
import 'package:agentctl/src/workspace/domain/shell.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:crypto/crypto.dart';

// quality-ignore: cohesion — GateOutcome getters split between exit code and JSON verdict, and both are views of one gate process result.

class GateOutcome {
  GateOutcome(this.exitCode, this.json, this.raw);

  final int exitCode;
  final Map<String, Object?> json;
  final String raw;

  String evidence = '';

  bool get ok => exitCode == 0;

  bool get failedOnDiff => const <String>[
    'outside_files',
    'forbidden',
    'postconditions',
    'stub_drift',
    'outside_tests',
  ].any((String k) => (json[k] as List<Object?>?)?.isNotEmpty ?? false);

  bool get timedOut => exitCode == ProcResult.timedOutCode;

  bool get broken => exitCode != 0 && exitCode != 1;
  String get summary => '${json['summary'] ?? json['error'] ?? tail(raw, 5)}';
  String? get report => json['report'] as String?;

  List<String> get failingErrors => <String>[
    for (final Object? e
        in (json['failing_errors'] as List<Object?>?) ?? const <Object?>[])
      '$e',
  ];

  static const Set<String> _volatileKeys = <String>{
    'report',
    'gate',
    'agent_dispute',
    'agent_blocked',
    'agent_budget',
    'packages_run',
    'cached',
  };

  String get fingerprint {
    Object? canonical(Object? v) => switch (v) {
      Map<Object?, Object?>() => <String, Object?>{
        for (final String k in v.keys.map((Object? k) => '$k').toList()..sort())
          k: canonical(v[k]),
      },
      List<Object?>() => <Object?>[for (final Object? e in v) canonical(e)],
      _ => v,
    };
    final Map<String, Object?> stable = <String, Object?>{
      for (final MapEntry<String, Object?> e in json.entries)
        if (!_volatileKeys.contains(e.key)) e.key: e.value,
    };
    return sha256
        .convert(utf8.encode(jsonEncode(canonical(stable))))
        .toString();
  }

  String get feedback =>
      const JsonEncoder.withIndent('  ').convert(json..remove('gate'));
}

String reportEvidence(
  Map<String, Object?> details, {
  int perEntry = 12,
  int maxLines = 40,
}) {
  final List<String> out = <String>[];
  for (final MapEntry<String, Object?>(:String key, :Object? value)
      in details.entries) {
    if (out.length >= maxLines) {
      break;
    }
    final List<String> lines = _evidenceLines(value);
    if (lines.isEmpty) {
      continue;
    }
    final List<String> shown = _lastLines(lines, perEntry);
    out
      ..add('# $key${shown.length < lines.length ? ' (tail)' : ''}')
      ..addAll(shown);
  }
  return (out.length > maxLines ? out.sublist(0, maxLines) : out).join('\n');
}

List<String> _evidenceLines(Object? value) {
  final String text = value is String
      ? value
      : const JsonEncoder.withIndent(' ').convert(value);
  return <String>[
    for (final String l in text.trim().split('\n'))
      if (l.trim().isNotEmpty)
        if (l.length > 200) '${l.substring(0, 199)}…' else l,
  ];
}

List<String> _lastLines(List<String> lines, int count) =>
    lines.length > count ? lines.sublist(lines.length - count) : lines;

abstract interface class Gates {
  Future<GateOutcome> run(List<String> args, {bool device = false});
}

/// The outcome of a gate process: its last stdout line that is a JSON object
/// (the gate's verdict), or an empty map when there is none.
GateOutcome gateOutcomeOf(ProcResult r) {
  Map<String, Object?> json = const <String, Object?>{};
  for (final String line in r.stdout.split('\n').reversed) {
    if (!line.startsWith('{')) {
      continue;
    }
    try {
      json = jsonDecode(line) as Map<String, Object?>;
      break;
    } on FormatException {
      continue;
    }
  }
  return GateOutcome(r.exitCode, <String, Object?>{...json}, r.output);
}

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

  final Map<String, String> env;

  final Budgets budgets;

  @override
  Future<GateOutcome> run(List<String> args, {bool device = false}) async {
    final ProcResult r = await launcher.run(
      <String>[bin, ...args],
      cwd: ws.root,
      env: env,
      timeout: budgets.gateTimeout(args.first, device: device),
    );
    return gateOutcomeOf(r);
  }
}
