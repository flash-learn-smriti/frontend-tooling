---
tags:
  - spec-note
topic: agentctl_dep
kind: entity
---
# DepEntry

One `deps: add:` entry, parsed: `[dev:]name[:constraint]`, the descriptor syntax `pub add` takes.

Where it lives: `tool/agentctl/lib/src/plan/domain/entities/dep_entry.dart`, freezed
`DepEntry({required String name, String? constraint, @Default(false) bool dev})`.

## Facts

- `DepEntry.parse(raw)` strips one leading `dev:`, then reads a name and, after the next `:`, a
  constraint. It returns null for: a `{` anywhere (path, git, hosted sources), a leading
  `override:`, a name not matching `^[a-z_][a-z0-9_]*$`, an empty constraint after `:`, and a
  constraint that is none of `any`, `V`, `^V`, or one or two comparator terms
  (`>=V`, `>V`, `<=V`, `<V`, space-separated). `V` is
  `\d+\.\d+\.\d+(-[0-9A-Za-z.]+)?(\+[0-9A-Za-z.]+)?`.
- `any` parses; the shape rule rejects it ([[specs/agentctl_dep/notes/deps_declaration|deps declaration]]).
- `descriptor` is what the deps phase passes to `pub add`: `dev:` kept, `:any` for a bare name
  (`design` → `design:any`, `dev:fuzz_support` → `dev:fuzz_support:any`,
  `collection:^1.19.0` unchanged).

## Decisions

D6, D8.
