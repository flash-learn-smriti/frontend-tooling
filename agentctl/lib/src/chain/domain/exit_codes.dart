/// Exit code asking the caller to start agentctl again: preflight's switch
/// or restack changed the agentctl code this process already runs.
const chainRestartCode = 75;

/// Exit code of a run that stopped on the network, GitHub or an orchestrator
/// error, not on the work: re-running it unchanged is right.
const chainInfraCode = 3;
