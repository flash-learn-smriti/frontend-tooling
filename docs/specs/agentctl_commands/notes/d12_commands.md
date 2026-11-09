---
tags:
  - spec-note
topic: agentctl_commands
kind: decision
id: D12
---
# D12 · Commands

One class per command in `lib/src/<area>/presentation/commands/<name>_command.dart`, `@Injectable(as: AgentctlCommand)`, root scope, no constructor parameters; `run()` reads run-scope values from `GetIt.instance` as the `switch` did. *(planner)*
