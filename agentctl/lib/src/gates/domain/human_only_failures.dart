const String agentctlDir = 'tool/agentctl';

List<String> humanOnlyFailures(Object? failing, {required bool selfHosting}) =>
    <String>[
      if (!selfHosting && failing is Map && failing.containsKey(agentctlDir))
        agentctlDir,
    ];
