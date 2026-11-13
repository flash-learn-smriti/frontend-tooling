---
tags:
  - spec-note
topic: agentctl_finish
kind: decision
id: D14
---
# D14 · Chains and versions

Chain 01 (agent, `tool/agentctl`) builds the command bottom-up: parsers, note shape, rewrites, the migration, the presentation function, the command, its registration. Chain 02 is a [[specs/agentctl_finish/notes/human_chain|human chain]]: the `just` recipe and docs, then the ten tooling specs, then the eight app specs. `tool/agentctl` goes 0.92.0 → 0.93.0 (a new command) in chain 01 and → 0.93.1 (docs) in chain 02. *(planner)*
