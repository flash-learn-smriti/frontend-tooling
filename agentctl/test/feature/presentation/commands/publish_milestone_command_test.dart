import 'package:agentctl/src/feature/presentation/commands/publish_milestone_command.dart';
import 'package:agentctl/src/workspace/data/repositories/config_repository.dart';
import 'package:agentctl/src/workspace/domain/repositories/config_repository_interface.dart';
import 'package:get_it/get_it.dart';
import 'package:test/test.dart';

import '../../../support/command_harness.dart';

void main() {
  late CommandHarness harness;

  setUp(() {
    harness = CommandHarness();
    for (final String tool in <String>['bash', 'git', 'just']) {
      harness.files.write('/usr/bin/$tool', '');
    }
    GetIt.instance.registerSingleton<ConfigRepositoryInterface>(
      ConfigRepository('/w/tool/agentctl/config.yaml', files: harness.files),
    );
  });
  tearDown(GetIt.instance.reset);

  test('publish-milestone with no board config exits 2 naming '
      'tool/agentctl/config.yaml (A18)', () async {
    expect(
      await harness.dispatch(PublishMilestoneCommand(), <String>['slug']),
      2,
    );
    expect(harness.firstErrorLine, contains('tool/agentctl/config.yaml'));
  });
}
