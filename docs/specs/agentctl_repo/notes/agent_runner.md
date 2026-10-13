---
tags:
  - spec-note
topic: agentctl_repo
kind: component
---
# AgentRunner

How a role's agent is launched: `abstract interface class AgentRunner { Future<Either<Failure,
AgentOutcome>> run(AgentSpec spec); }`.

Where it lives: `tool/agentctl/lib/src/agents/domain/agent_runner.dart`; `AgentSpec` and
`AgentOutcome` in `tool/agentctl/lib/src/agents/domain/entities/`; `ClaudeCli` in
`tool/agentctl/lib/src/agents/data/claude_cli.dart`; `StreamParser` in
`tool/agentctl/lib/src/agents/data/stream_parser.dart`; `StreamEvent` in
`tool/agentctl/lib/src/agents/data/models/stream_event.dart`.

## Facts

- `AgentOutcome` becomes freezed (same fields and defaults, `status`, `transient`);
  `AgentSpec` keeps its hand-written `copyWith`, `resumed` and `args()` (D22).
- `StreamEvent` is a freezed union read from one stream line by
  `static StreamEvent? fromLine(String line)`: `init` (tools, agents, skills, slash commands),
  `assistant` (message id, `Usage`, tool uses as name plus input map), `rateLimit` (status,
  resetsAt), `compactBoundary` (trigger, preTokens), `result` (the raw map, kept for
  `structured_output` and the rest), `other` (any other type). Null for a line that does not
  start with `{` or does not decode to a map.
- `StreamParser` keeps its public API (`add`, `outcome`, `calls`, `streamed`, `firstContext`,
  `peakContext`, `tools`, `leakedTools`, the `init*` lists, `rejectedUntil`, `result`) and
  builds it from `StreamEvent`s.
- `ClaudeCli` keeps its constructor and gains `Clock clock` and `ProcessControl control`; a
  `ProcessException` from `Process.start` (e.g. a missing worktree directory) is
  `Left(Failure.process(executable, 127, e.message))`; a missing executable is not one (`setsid`
  starts and exits 127, a `crash` outcome as today); a run
  that started always ends `Right` (a crash is `subtype: crash`, as today).
- The chain run folds the `Either` with `orThrow()` (D20).

## Decisions

D20, D22.
