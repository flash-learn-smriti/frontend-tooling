---
tags:
  - spec-note
topic: agentctl_filesys
kind: component
---
# ClaudeCli

The `claude -p` launcher (`tool/agentctl/lib/src/agents/data/claude_cli.dart`), the
`AgentRunner` adapter; already takes a `Clock` and a `ProcessControl`.

## Facts

- The only transcript writer: `<state>/logs/<session>.jsonl` through an append-mode sink, one
  stdout line per `writeln`, `# stderr: …` at the end. After 02-12 it takes `required FileStore files` (`agents/data` may not import
  `workspace/data`, so no default) and opens the sink with `files.openAppend`
  ([[specs/agentctl_filesys/notes/line_sink|LineSink]]).
- Constructed in `entry.dart` and `lib/agentctl.dart` only (`probeContext` gets a runner through
  its `runnerFor` callback); already in `constructedOnlyInData`.

## Decisions

D10.
