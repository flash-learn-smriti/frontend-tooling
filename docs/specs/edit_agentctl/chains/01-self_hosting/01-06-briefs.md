---
id: 01-06
title: "briefs read agentctl files under the flag"
packages: [tool/agentctl]
tdd: strict
runner: human
decisions: [D28]
read: ["tool/agentctl/lib/src/orchestrator/briefs.dart"]
files:
  - tool/agentctl/lib/src/orchestrator/briefs.dart
tests:
  - file: tool/agentctl/test/orchestrator_units_test.dart
    cases:
      - "under the flag a tool/agentctl read entry is not inlined into the brief (A30)"
      - "under the flag a docs read entry is still inlined (A30)"
      - "(guard) without the flag a tool/agentctl read entry is inlined (A30, A28)"
passes_at_red: ["(guard) without the flag a tool/agentctl read entry is inlined (A30, A28)"]
verify: ["cd tool/agentctl && dart analyze --fatal-infos && dart test test/orchestrator_units_test.dart"]
forbid: []
commit: "feat(agentctl): briefs leave agentctl files to self-hosted agents"
---
# 01-06 · briefs read agentctl files under the flag

Part of [[specs/edit_agentctl/plan|plan]] · [[specs/edit_agentctl/notes/self_hosting|self hosting]].

## Goal

A [[specs/edit_agentctl/notes/self_hosting|self hosting]] agent reads the agentctl files it edits instead of getting a stale inlined copy.

## Do

- `stepContext` and its helpers: pass `plan.selfHosting` at each `isProtectedPath` call (three in `briefs.dart`).
- Under the flag a `tool/agentctl` `read:` entry is listed by path in the brief, like a package file.

## Don't

- Don't change `pre_read.sh`: with the path unprotected it no longer blocks the read.
