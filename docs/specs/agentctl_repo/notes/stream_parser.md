---
tags:
  - spec-note
topic: agentctl_repo
kind: component
---
# StreamParser

Parses a claude `stream-json` transcript into calls, usage, context, tools and an `AgentOutcome`.

Where it lives: `tool/agentctl/lib/src/orchestrator/claude.dart` today; `tool/agentctl/lib/src/agents/data/stream_parser.dart` from 06-02.

## Facts

- From 06-02 it reads `StreamEvent`s ([[specs/agentctl_repo/notes/agent_runner|AgentRunner]]); its public API stays.
- Also used by `reconcileLedger` in `run_chain.dart` and by `probe_context.dart`.

## Decisions

D3, D21.
