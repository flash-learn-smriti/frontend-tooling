---
id: 01-01
title: "LinkedNote, and a spec's notes and bodies"
packages: [tool/agentctl]
tdd: strict
version: 0.82.0
decisions: [D3, D4, D11, D23]
read: []
files:
  - tool/agentctl/lib/src/plan/domain/entities/linked_note.dart
  - tool/agentctl/lib/src/plan/domain/spec_notes.dart
stubs: |
  // lib/src/plan/domain/entities/linked_note.dart
  @freezed
  abstract class LinkedNote with _$LinkedNote {
    const factory LinkedNote({
      required String path,
      required String name,
      required String body,
      String? topic,
      String? kind,
      String? id,
      @Default(false) bool specNote,
    }) = _LinkedNote;
    /// The note at [path]: its frontmatter values and its body.
    static LinkedNote parse(String path, String source) =>
        throw UnimplementedError('tdd-stub');
  }

  // lib/src/plan/domain/spec_notes.dart
  /// Every `*.md` directly under the spec's `notes/`, in path order.
  List<LinkedNote> specNotes(Workspace ws, Plan plan) =>
      throw UnimplementedError('tdd-stub');

  /// The spec's prose by path: requirements.md and plan.md without their
  /// frontmatter, and each step's body.
  Map<String, String> specBodies(Workspace ws, Plan plan) =>
      throw UnimplementedError('tdd-stub');
tests:
  - file: tool/agentctl/test/plan/domain/spec_notes_test.dart
    cases:
      - "parses tags, topic, kind and id from a note's frontmatter, flow or block (A1)"
      - "leaves every frontmatter value null and keeps the whole file as the body when there is no frontmatter (A1)"
      - "loads every .md directly under notes/ in path order and nothing else (A2)"
      - "has no notes for a spec without a notes/ folder (A2)"
      - "collects requirements.md and plan.md without their frontmatter and each step by its path (A3)"
      - "leaves a missing requirements.md or plan.md out of the bodies (A3)"
exemplar: tool/agentctl/test/spec_frontmatter_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos lib && dart test test/structure_test.dart test/plan/domain/spec_notes_test.dart"
forbid: ['\bprint\(', 'dart:io']
forbid_tests: ['Fixture\.create\(', 'Directory\.systemTemp', '\bProcess\.']
commit: "feat(agentctl): LinkedNote and the spec's notes and bodies"
---
# 01-01 · LinkedNote

Part of [[specs/agentctl_linked_notes/plan|plan]] ·
[[specs/agentctl_linked_notes/notes/linked_note|LinkedNote]].

## Goal

One reader for a spec's notes and prose: each note parsed into its frontmatter values and body,
and the spec's files collected by path (A1, A2, A3).

## Do

- `lib/src/plan/domain/entities/linked_note.dart`: `LinkedNote` of the stubs. `parse` takes the
  leading frontmatter block, reads it with `loadYaml`, and fills `topic`, `kind` and `id` from
  its string values, `specNote` from a `tags` list holding `spec-note`, `name` from the file
  name without `.md` and `body` from the source minus that block, trimmed. Frontmatter that is
  absent, unparsable or not a map leaves the three null and `specNote` false.
- Regenerate and commit its freezed part (`dart run tool/agentctl/bin/gen.dart tool/agentctl`
  from the repo root).
- `lib/src/plan/domain/spec_notes.dart`: `specNotes` lists `<plan.dir>/notes` through
  `ws.files.list(ws.abs(...))` — files only, `.md` only, not recursive, sorted by path, each
  note's `path` built back as `'${plan.dir}/notes/<basename>'` — and returns `const []` when
  `ws.exists` says the folder is absent, which `list` would otherwise answer with a `Left`; `specBodies` returns `plan.requirements`
  and `<plan.dir>/plan.md` with their leading frontmatter stripped (only when they exist) plus
  `step.path: step.body` for every step of every chain.
- Add the shared test builders this feature's steps reuse to
  `test/support/plan_builders.dart`: `noteOf({name, kind, id, topic = 'topic', body = '',
  specNote = true})` returning a `LinkedNote` at `docs/specs/topic/notes/<name>.md`; an optional
  `format` on `planOf`; `decisions` and `cases` on `planStep`, which keeps the source it parsed
  so `stepSource(step)` and `writeStep(ws, step)` can write that same file.
- Tests build an in-memory workspace (`Workspace('/w', RecordingShell(), files:
  MemoryFileStore())`) and a plan from `planOf` with one `planStep`; notes written:
  `d2_rollout.md` with a block `tags:` list, `topic: topic`, `kind: decision`, `id: D2` and the
  body `# D2 · rollout\n\nBODY`; `a3_x.md` with `tags: [spec-note]`; `plain.md` with no
  frontmatter; and `shot.png`.

## Don't

- Don't judge `kind`, `id` or the `spec-note` tag here: 01-02 does, over these values.
- Don't follow a `notes/` subfolder, and don't read a note anywhere else in `lib/` — every rule
  takes the parsed notes.
- Don't touch `identifier_rules.dart`: 01-07 moves it onto `specBodies`.
