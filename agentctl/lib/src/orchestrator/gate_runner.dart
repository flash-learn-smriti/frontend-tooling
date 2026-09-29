import 'dart:convert';

import '../shell.dart';
import '../workspace.dart';

class GateOutcome {
  GateOutcome(this.exitCode, this.json, this.raw);

  final int exitCode;
  final Map<String, Object?> json;
  final String raw;

  bool get ok => exitCode == 0;

  /// Exit 2: bad usage or an environment the gate can't run in.
  bool get broken => exitCode != 0 && exitCode != 1;
  String get summary => '${json['summary'] ?? json['error'] ?? tail(raw, 5)}';
  String? get report => json['report'] as String?;

  /// The compact form fed back to the next rung.
  String get feedback =>
      const JsonEncoder.withIndent('  ').convert(json..remove('gate'));
}

abstract interface class Gates {
  Future<GateOutcome> run(List<String> args);
}

/// Runs `agentctl <gate> …` from the compiled binary inside the gate sandbox
/// (`tool/agentctl/sandbox/run.sh`): gates execute agent-written tests.
class SandboxedGates implements Gates {
  SandboxedGates(this.ws, {required this.bin, required this.env});

  final Workspace ws;
  final String bin;

  /// `AGENT_SDK`, `AGENT_BIN_DIR`, … for the sandbox script.
  final Map<String, String> env;

  @override
  Future<GateOutcome> run(List<String> args) async {
    final r = await ws.shell.runWithEnv(
      'bash',
      ['tool/agentctl/sandbox/run.sh', bin, ...args],
      cwd: ws.root,
      env: env,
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
