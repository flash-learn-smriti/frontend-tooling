---
tags:
  - spec-note
topic: agentctl_legacy
kind: rule
---
# Move rules

How a `tdd: refactor` step moves a file to its home in the
[[specs/agentctl_legacy/notes/placement_map|placement map]].

## Facts

- `git mv` the file to its new path; the body stays byte for byte, except what the step's **Do**
  names. The `check` gate sees a move as a delete plus an add, so `files:` lists both paths.
- Repoint every importer in `lib/`, `bin/` and `test/` at the new path in the same step. An
  importer outside `files:` may change only its `import`/`export` lines; import only what it
  uses, so `dart analyze --fatal-infos` stays clean (no unused import).
- Leave nothing at the old path: no re-export, no forwarding file, no stale generated twin —
  `git mv` a file's `.freezed.dart` twin alongside it before regenerating.
- Move the step's tests too, as the placement map names them: `git mv`, imports only. Every case
  keeps its name and its assertions (A12).
- A moved or changed file with a `part` (a freezed twin), an `@injectable`-family annotation, or
  one the generated container (`lib/src/core/di/injection.config.dart`) imports, needs codegen: from the repo root run
  `dart run tool/agentctl/bin/gen.dart tool/agentctl` and commit what it writes. Generated files
  never count against `files:`. Never put codegen in `verify:`.
- A file moved into an area imports area files only as the import rules allow (D5); a legacy
  file it imports is not judged until the last chain.
- Never reorder, merge or reword a log line, JSON key, error text or exit code.

## Decisions

D3, D11, D15.
