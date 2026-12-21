import 'package:agentctl/src/workspace/domain/host_profile.dart';
import 'package:test/test.dart';
import 'package:ws_runner/ws_runner.dart' show HostSdk;

const HostProfile kFrontendProfile = HostProfile();

const HostProfile kDartProfile = HostProfile(
  sdk: HostSdk.dart,
  baseBranch: 'main',
  agentctlDir: 'packages/agentctl',
  protectedPaths: <String>['.github', 'docs', 'justfile'],
  testingGuide: null,
  testSupportLib: null,
  env: null,
);

void useProfile(HostProfile profile) {
  HostProfile.current = profile;
  addTearDown(HostProfile.reset);
}
