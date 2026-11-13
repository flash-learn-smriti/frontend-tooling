---
id: 03-02
title: "Brief fragments"
packages: [tool/agentctl]
tdd: refactor
decisions: [D16, D23]
read: []
files:
  - tool/agentctl/lib/src/agents/domain/brief_fragments.dart
  - tool/agentctl/lib/src/orchestrator/briefs.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/orchestrator_units_test.dart test/gen_entry_test.dart test/chain/presentation/agents/ladder_test.dart"
forbid: ['\bprint\(', 'agentctl\.dart gen']
commit: "refactor(agentctl): ground rules and failure sections into agents/domain"
---
# 03-02 · Brief fragments

Part of [[specs/agentctl_commands/plan|plan]] · [[specs/agentctl_commands/notes/split_map|split map]] · [[specs/agentctl_commands/notes/move_rules|move rules]].

## Goal

`groundRules`, `capDiff` and `failuresSection` live in `agents/domain/brief_fragments.dart` (A1).

## Do

- `tool/agentctl/pubspec.yaml` keeps its version.
- `lib/src/agents/domain/brief_fragments.dart`: the three functions, bodies unchanged (`groundRules` still names `tool/agentctl/bin/gen.dart`). It imports `orchestrator/gate_runner.dart` ([[specs/agentctl_commands/notes/gate_outcome|GateOutcome]], legacy) and `plan/domain/spec_text.dart` (`fenced`) — nothing else unless the analyzer asks.
- `lib/src/orchestrator/briefs.dart`: delete them and drop any import only they used; `stepContext` uses none of the three and keeps its `protected_paths.dart` import.
- Repoint the importers that use them (the phases, `chain_gate.dart`, `finding_fixer.dart`, `skeptic.dart`, `review_pipeline.dart`, `arbiter.dart`, `probe_context.dart`, `orchestrator_units_test.dart`) with import-only edits.
- `test/gen_entry_test.dart`: the list of sources it scans names `lib/src/agents/domain/brief_fragments.dart` in place of `lib/src/orchestrator/briefs.dart` (the case keeps its name and assertions).

## Don't

- Don't change a word of `groundRules`' text: agents and `gen_entry_test.dart` read it.
