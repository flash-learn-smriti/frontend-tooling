import 'package:path/path.dart' as p;

import '../../workspace/domain/shell.dart';
import '../../workspace/domain/workspace.dart';
import 'sandbox_launcher.dart';

const _dir = 'tool/agentctl';

/// Whether a self-hosted phase that left [pending] paths uncommitted needs
/// agentctl's generated files rebuilt: a pending path under `tool/agentctl/`
/// and `build_runner` in its pubspec.
bool wantsCodegen(
  Workspace ws,
  List<String> pending, {
  required bool selfHosting,
}) {
  if (!selfHosting || !pending.any((c) => c.startsWith('$_dir/'))) {
    return false;
  }
  final pubspec = '$_dir/pubspec.yaml';
  return ws.exists(pubspec) &&
      RegExp(
        r'^\s*build_runner\s*:',
        multiLine: true,
      ).hasMatch(ws.read(pubspec));
}

/// `build_runner build` in `tool/agentctl` through [launcher]: build hooks are
/// agent-controlled code, so it runs in the gate sandbox, never on the host.
/// [env] is the run's sandbox env.
Future<ProcResult> agentctlCodegen(
  Workspace ws,
  SandboxLauncher launcher,
  Map<String, String> env,
) => launcher.run(
  ['dart', 'run', 'build_runner', 'build', '-d'],
  cwd: p.join(ws.root, _dir),
  env: {...env, 'AGENT_SELF_HOSTING': '1'},
);
