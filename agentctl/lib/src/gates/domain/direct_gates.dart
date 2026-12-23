import 'package:agentctl/src/chain/domain/entities/budgets.dart' show Budgets;
import 'package:agentctl/src/gates/domain/gates.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';

/// Runs the agentctl gate binary in the worktree without the sandbox, for the
/// gates that must reach the network (ssh to the platform hosts, gradle, pub).
class DirectGates implements Gates {
  DirectGates(
    this.ws, {
    required this.bin,
    required this.env,
    this.budgets = const Budgets(),
  });

  final Workspace ws;
  final String bin;
  final Map<String, String> env;
  final Budgets budgets;

  @override
  Future<GateOutcome> run(List<String> args, {bool device = false}) async =>
      gateOutcomeOf(
        await ws.shell.runWithEnv(
          bin,
          args,
          cwd: ws.root,
          env: env,
          timeout: budgets.gateTimeout(args.first, device: device),
        ),
      );
}
