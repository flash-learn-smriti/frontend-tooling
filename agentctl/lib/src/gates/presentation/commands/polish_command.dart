import 'package:agentctl/src/core/cli/agentctl_command.dart';
import 'package:agentctl/src/core/provide.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/gates/domain/step_context.dart';
import 'package:agentctl/src/gates/presentation/polish_gate.dart';
import 'package:agentctl/src/workspace/domain/repositories/git_repository_interface.dart';
import 'package:injectable/injectable.dart';

@Injectable(as: AgentctlCommand)
class PolishCommand extends GateCommand {
  PolishCommand({required super.workspaceOf, required this.gitOf}) {
    argParser
      ..addFlag('verify', negatable: false)
      ..addFlag('then-verify', negatable: false);
  }

  final Provide<GitRepositoryInterface> gitOf;

  @override
  String get name => 'polish';

  @override
  String get description =>
      'format + fix + analyze (verify: test invariants; then-verify: both '
      'in one run)';

  @override
  Future<GateResult> gate() async {
    final StepContext ctx = await StepContext.load(
      workspace,
      arg(0, 'topic'),
      arg(1, 'step'),
      git: gitOf(),
    );
    return argResults!.flag('verify')
        ? polishVerify(ctx)
        : polish(ctx, thenVerify: argResults!.flag('then-verify'));
  }

  @override
  String reportName(GateResult result) => '${arg(1, 'step')}-${result.gate}';
}
