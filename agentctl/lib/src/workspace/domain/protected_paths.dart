import 'package:agentctl/src/workspace/domain/host_profile.dart';
import 'package:path/path.dart' as p;

List<String> get protectedPaths {
  final HostProfile host = HostProfile.current;
  final String own = host.agentctlDir;
  return <String>[
    ...host.protectedPaths,
    if (!p.isAbsolute(own) &&
        !host.protectedPaths.any(
          (String path) => own == path || own.startsWith('$path/'),
        ))
      own,
  ];
}

String get _selfHostedLocked =>
    HostProfile.current.agentctlPath('analysis_options.yaml');

bool isProtectedPath(String path, {bool selfHosting = false}) {
  final HostProfile host = HostProfile.current;
  if (selfHosting &&
      host.inAgentctl(path) &&
      path != host.agentctlDir &&
      path != _selfHostedLocked) {
    return false;
  }
  return protectedPaths.any((String p) => path == p || path.startsWith('$p/'));
}
