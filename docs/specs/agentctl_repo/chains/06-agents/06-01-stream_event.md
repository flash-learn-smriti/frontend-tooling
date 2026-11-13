---
id: 06-01
title: "Claude stream event DTOs"
packages: [tool/agentctl]
tdd: strict
decisions: [D21, D23]
read: []
files:
  - tool/agentctl/lib/src/agents/data/models/stream_event.dart
stubs: |
  // tool/agentctl/lib/src/agents/data/models/stream_event.dart — freezed union
  @freezed sealed class StreamEvent with _$StreamEvent {
    const factory StreamEvent.init({required List<String> tools, required List<String> agents,
      required List<String> skills, required List<String> slashCommands}) = InitEvent;
    const factory StreamEvent.assistant({required String messageId, required Usage usage,
      required List<({String name, Map<String, Object?> input})> toolUses}) = AssistantEvent;
    const factory StreamEvent.rateLimit({required String status, DateTime? resetsAt}) = RateLimitEvent;
    const factory StreamEvent.compactBoundary({String? trigger, int? preTokens}) = CompactBoundaryEvent;
    const factory StreamEvent.result(Map<String, Object?> raw) = ResultEvent;
    const factory StreamEvent.other(String type) = OtherEvent;
    static StreamEvent? fromLine(String line) => throw UnimplementedError('tdd-stub');
  }
tests:
  - file: tool/agentctl/test/agents/data/models/stream_event_test.dart
    cases:
      - "an init line yields its tools, agents, skills and slash commands (A5)"
      - "an assistant line yields its message id, usage and tool uses (A5)"
      - "a rejected rate_limit_event yields its status and reset time (A5)"
      - "a result line keeps the whole map (A5)"
      - "a compact_boundary line yields its trigger and pre-compaction tokens"
      - "a line that is not JSON or not an object yields null (A5)"
exemplar: tool/agentctl/test/core/failure_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/agents/data/models/stream_event_test.dart"
forbid: ['\bprint\(']
commit: "feat(agentctl): claude stream event DTOs"
---
# 06-01 · Claude stream event DTOs

Part of [[specs/agentctl_repo/plan|plan]] · [[specs/agentctl_repo/notes/agent_runner|AgentRunner]].

## Goal

Each claude stream line is parsed once into a typed event ([[specs/agentctl_repo/notes/agent_runner|AgentRunner]]).

## Do

- `tool/agentctl/pubspec.yaml`: version `0.38.0` → `0.39.0` (first step of this chain).
- Read `StreamParser.add`, `_count` and `outcome` in `orchestrator/claude.dart`: every key they read from a line is a field here; `usage` uses `Usage.fromResult` (`orchestrator/ledger.dart`); `resetsAt` is epoch seconds in the stream.
- `fromLine` skips a line not starting with `{` and one whose JSON is not a map (null), as `add` does.
- Run `dart run tool/agentctl/bin/agentctl.dart gen tool/agentctl` from the repo root after changing an annotation, before your self-check; the generated files are committed.

## Don't

- Don't change `StreamParser` yet (06-02).
- Don't type the `result` map's fields: `outcome` keeps reading it.
