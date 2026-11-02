import '../core/failure_bridge.dart';
import '../github/data/datasources/gh_command.dart';
import '../github/domain/repositories/git_hub_repository_interface.dart';
import '../result.dart';
import '../shell.dart';
import 'retry.dart';

export '../github/domain/entities/github_entities.dart';

/// Everything the workflow does on GitHub. Only the orchestrator talks to
/// GitHub; agents have no `gh` and no network route to it.
// ponytail: stays until agentctl_commands moves its users.
typedef GitHub = GitHubRepositoryInterface;

/// Runs `gh`; a literal `@INPUT` arg is replaced by a temp file holding
/// [input]. A failure throws [GateError], [GateError.transient] when the
/// output reads like a network or GitHub outage; with a [retry] such a failure
/// is tried again until its budget is spent ([InfraFailure]). Returns trimmed
/// stdout.
Future<String> runGh(
  Shell shell,
  String cwd,
  List<String> args, {
  String? input,
  InfraRetry? retry,
}) => ghCommand(shell, cwd, args, input: input, retry: retry).orThrow();

/// Labels the workflow sets on chain PRs, and the spec-defect issue label.
const workflowLabels = {
  'agent:running': ('1D76DB', 'An agentctl chain run is in progress'),
  'agent:halted': ('D93F0B', 'The chain run halted and needs a human'),
  'agent:ready': ('0E8A16', 'The chain run finished; ready for review'),
  'agent:deferred': (
    'C5DEF5',
    'The chain run left review findings for the human reviewer',
  ),
  'agent:overridden': (
    'FBCA04',
    'A human replaced a gate verdict in this chain: review it harder',
  ),
  'spec-defect': ('B60205', 'The plan or requirements are wrong'),
  'amended': (
    '5319E7',
    'The plan-amender changed the spec after a spec_wrong ruling',
  ),
};
