import 'package:agentctl/src/core/cli/agentctl_command.dart';
import 'package:agentctl/src/core/provide.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/gates/presentation/quick_gate.dart';
import 'package:agentctl/src/workspace/domain/repositories/git_repository_interface.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:injectable/injectable.dart';

@Injectable(as: AgentctlCommand)
class QuickCommand extends GateCommand {
  QuickCommand({required super.workspaceOf, required this.gitOf}) {
    argParser
      ..addOption('since')
      ..addOption('require-new-test')
      ..addOption('allow-removed');
  }

  final Provide<GitRepositoryInterface> gitOf;

  @override
  String get name => 'quick';

  @override
  String get description =>
      'changed packages analyze clean and pass, no test removed or weakened '
      '(but the ones the file names); the package gained a test';

  @override
  Future<GateResult> gate() async {
    final Workspace ws = workspace;
    final String? allow = argResults!.option('allow-removed');
    return quick(
      ws,
      gitOf(),
      argResults!.option('since') ??
          (throw GateError('$name: missing --since=<value>\n$usage')),
      requireNewTest: argResults!.option('require-new-test'),
      allowRemoved: allow == null
          ? const <String>{}
          : readAllowRemoved(allow, files: ws.files),
    );
  }
}
