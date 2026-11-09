---
tags:
  - spec-note
topic: agentctl_repo
kind: behaviour
id: A5
---
# A5 · Given a claude stream with an

Given a claude stream with an `init` line (one `mcp__` tool), two `assistant` lines of one message id and one of another, a rejected `rate_limit_event`, a `result` line and a garbage line, when `StreamParser` reads it, then calls, usage, first and peak context, tools, leaked tools, `rejectedUntil` and the `AgentOutcome` equal today's; the garbage line is skipped.
