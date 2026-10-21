/// The self-hosted tool package's path.
const agentctlDir = 'tool/agentctl';

/// The packages of a chain gate's `failing_packages` ([failing], as the gate
/// reports it) that no agent may fix. `tool/agentctl` is human-only unless the
/// run is [selfHosting], when it is the one place an agent may write there.
List<String> humanOnlyFailures(Object? failing, {required bool selfHosting}) =>
    [
      if (!selfHosting && failing is Map && failing.containsKey(agentctlDir))
        agentctlDir,
    ];
