import 'package:agentctl/src/core/cli/agentctl_command.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/gates/presentation/static_checks.dart';
import 'package:agentctl/src/workspace/domain/repositories/git_repository_interface.dart';
import 'package:get_it/get_it.dart';
import 'package:injectable/injectable.dart';

@Injectable(as: AgentctlCommand)
class ChainLintCommand extends GateCommand {
  ChainLintCommand() {
    argParser.addOption('base');
  }

  @override
  String get name => 'chain-lint';

  @override
  String get description => 'the chain static checks: lint, format and docs';

  @override
  Future<GateResult> gate() async {
    final String base =
        argResults!.option('base') ??
        (throw GateError('$name: missing --base=<value>\n$usage'));
    final StaticChecks s = await runStaticChecks(
      workspace,
      GetIt.instance<GitRepositoryInterface>(),
      base,
    );
    final List<String> failed = <String>[
      for (final MapEntry<String, bool> e in s.checks.entries)
        if (!e.value) e.key,
    ];
    return GateResult(
      name,
      ok: failed.isEmpty,
      summary: failed.isEmpty
          ? 'chain-lint green: lint, format, docs'
          : 'failed: ${failed.join(', ')}',
      data: <String, Object?>{'checks': s.checks},
      details: s.details,
    );
  }
}
