import 'package:agentctl/src/gates/domain/sandbox_launcher.dart';
import 'package:agentctl/src/workspace/domain/host_profile.dart';
import 'package:agentctl/src/workspace/domain/shell.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:path/path.dart' as p;

String get _dir => HostProfile.current.agentctlDir;

bool wantsCodegen(
  Workspace ws,
  List<String> pending, {
  required bool selfHosting,
}) {
  if (!selfHosting || !pending.any((String c) => c.startsWith('$_dir/'))) {
    return false;
  }
  final String pubspec = '$_dir/pubspec.yaml';
  return ws.exists(pubspec) &&
      RegExp(
        r'^\s*build_runner\s*:',
        multiLine: true,
      ).hasMatch(ws.read(pubspec));
}

Future<ProcResult> agentctlCodegen(
  Workspace ws,
  SandboxLauncher launcher,
  Map<String, String> env,
) => launcher.run(
  <String>['dart', 'run', 'build_runner', 'build', '-d'],
  cwd: p.join(ws.root, _dir),
  env: <String, String>{...env, 'AGENT_SELF_HOSTING': '1'},
);
