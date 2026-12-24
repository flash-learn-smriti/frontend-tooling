import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/gates/presentation/docs_check.dart';
import 'package:agentctl/src/workspace/domain/host_profile.dart';
import 'package:agentctl/src/workspace/domain/repositories/git_repository_interface.dart';
import 'package:agentctl/src/workspace/domain/shell.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';

/// One bool per static check (`lint`, `format`, `docs`), and the output tail of
/// each failing check.
class StaticChecks {
  const StaticChecks({required this.checks, required this.details});

  final Map<String, bool> checks;
  final Map<String, Object?> details;
}

Future<StaticChecks> runStaticChecks(
  Workspace ws,
  GitRepositoryInterface git,
  String base,
) async {
  final Map<String, bool> checks = <String, bool>{};
  final Map<String, Object?> details = <String, Object?>{};

  Future<void> run(String check, Future<ProcResult> proc) async {
    final ProcResult r = await proc;
    checks[check] = r.ok;
    if (!r.ok) {
      details[check] = tail(r.output);
    }
  }

  final Recipe lint =
      HostProfile.current.commands.lint ?? const Recipe(<String>['true']);
  await run(
    'lint',
    ws.runWithEnv(
      lint.executable,
      lint.arguments,
      env: <String, String>{'LINT_BASE': ''},
    ),
  );
  await run(
    'format',
    ws.run('dart', <String>[
      'format',
      '--output=none',
      '--set-exit-if-changed',
      '.',
    ]),
  );

  final GateResult docs = await docsCheck(ws, git);
  checks['docs'] = docs.ok;
  if (!docs.ok) {
    details['docs'] = docs.details['issues'];
  }
  return StaticChecks(checks: checks, details: details);
}
