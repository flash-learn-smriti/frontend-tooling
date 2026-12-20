import 'package:agentctl/src/workspace/domain/host_profile.dart';

String get agentctlDir => HostProfile.current.agentctlDir;

List<String> humanOnlyFailures(Object? failing, {required bool selfHosting}) =>
    <String>[
      if (!selfHosting && failing is Map && failing.containsKey(agentctlDir))
        agentctlDir,
    ];
