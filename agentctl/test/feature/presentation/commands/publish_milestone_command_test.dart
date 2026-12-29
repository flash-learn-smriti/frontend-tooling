import 'package:agentctl/src/feature/domain/local_env.dart';
import 'package:agentctl/src/feature/presentation/commands/publish_milestone_command.dart';
import 'package:agentctl/src/github/domain/repositories/board_for.dart';
import 'package:agentctl/src/github/domain/repositories/git_hub_repository_interface.dart';
import 'package:agentctl/src/workspace/data/repositories/config_repository.dart';
import 'package:agentctl/src/workspace/domain/repositories/config_repository_interface.dart';
import 'package:test/test.dart';

import '../../../support/command_harness.dart';

void main() {
  late CommandHarness harness;

  setUp(() {
    harness = CommandHarness();
    for (final String tool in <String>['zsh', 'git', 'just']) {
      harness.files.write('/usr/bin/$tool', '');
    }
  });

  PublishMilestoneCommand command() => PublishMilestoneCommand(
    workspaceOf: harness.workspaceOf,
    configOf: provided<ConfigRepositoryInterface>(
      ConfigRepository('/w/tool/agentctl/config.yaml', files: harness.files),
    ),
    gitHubOf: notProvided<GitHubRepositoryInterface>(),
    boardForOf: BoardForProvider(
      () => throw StateError('BoardFor is not provided in this test'),
    ),
    repoForOf: RepoForProvider(
      () => throw StateError('RepoFor is not provided in this test'),
    ),
  );

  test('publish-milestone with no board config exits 2 naming '
      'tool/agentctl/config.yaml (A18)', () async {
    expect(await harness.dispatch(command(), <String>['slug']), 2);
    expect(harness.firstErrorLine, contains('tool/agentctl/config.yaml'));
  });
}
