import 'package:agentctl/src/feature/domain/local_env.dart';
import 'package:agentctl/src/workspace/domain/shell.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';

Future<void> trustWorktreeMise(Workspace wtWs, Say say) async {
  if (!wtWs.exists('mise.toml')) {
    return;
  }
  final ProcResult r = await wtWs.run('mise', <String>[
    'trust',
    wtWs.abs('mise.toml'),
  ]);
  if (!r.ok) {
    say(
      '⚠ mise trust failed for ${wtWs.root}: run `mise trust` in that worktree '
      'before using its mise tools',
    );
  }
}
