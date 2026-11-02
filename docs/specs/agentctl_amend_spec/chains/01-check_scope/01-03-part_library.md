---
id: 01-03
title: "An import-only edit of a listed part's library is in scope"
packages: [tool/agentctl]
tdd: strict
decisions: [D23]
read: []
files:
  - tool/agentctl/lib/src/gates/domain/files_scope.dart
  - tool/agentctl/lib/src/gates/presentation/check_gate.dart
stubs: |
  // lib/src/gates/domain/files_scope.dart
  /// The files the `part` directives of [library], the source of the
  /// library at [path], name, as workspace paths.
  List<String> partsOf(String path, String library) =>
      throw UnimplementedError('tdd-stub');
tests:
  - file: tool/agentctl/test/check_gate_test.dart
    cases:
      - "an import-only edit of the library of a listed part is not reported in a strict step (A22)"
      - "a body edit of the library of a listed part is reported (A22)"
      - "an import-only edit of a library none of whose parts is listed is reported in a strict step (A22)"
      - "an edit adding imports and the part directive of a new listed part is not reported (A22)"
      - "partsOf reads either quote over two lines, and skips part of and package: parts (A22)"
passes_at_red:
  - "a body edit of the library of a listed part is reported (A22)"
  - "an import-only edit of a library none of whose parts is listed is reported in a strict step (A22)"
exemplar: tool/agentctl/test/workspace/data/repositories/git_repository_changes_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos lib && dart test test/structure_test.dart test/check_gate_test.dart test/gates/domain/files_scope_test.dart"
forbid: ['\bprint\(']
commit: "fix(agentctl): a listed part's library may change its imports"
---
# 01-03 · Part library

Part of [[specs/agentctl_amend_spec/plan|plan]] · [[specs/agentctl_amend_spec/notes/agent_changes|agent changes]].

## Goal

A part file can't have imports, so when a step lists one, the imports it needs land in its
library. That edit is in scope without listing the library, in every `tdd` mode, while any other
edit of the library is still outside `files:` (A22).

## Do

- `files_scope.dart`: `partsOf` of the stubs. Each `part '<uri>';` directive (single or double
  quotes, possibly over two lines) gives `p.posix.normalize(p.posix.join(p.posix.dirname(path),
  uri))`; `part of` directives and `package:` URIs give nothing.
- `check_gate.dart`, the `outsideFiles` list: a change is also in scope when the library's
  `partsOf(c.path, ctx.ws.read(c.path))` contains an entry of `step.files` and, with every
  `part` directive naming a listed file also left out on both sides, it changed nothing but
  directives since `base` (as `_importsOnly` compares with `withoutDirectives`). So a new listed
  part's `part` line counts as a directive. The refactor rule stays as it is.
- Tests go in the group `an edit outside files: that only changes imports` of
  `check_gate_test.dart`, on a strict step whose `files:` lists `packages/demo/lib/src/user_part.dart`,
  a `part of 'user.dart';` file beside the group's `user` library. `user.dart` is committed with
  `part 'user_part.dart';` before the step base, except in the new-part case, where the step adds
  both the part file and that line. The `partsOf` case calls it on string literals.

## Don't

- Don't read a part's `part of` to find its library: the library's `part` directives decide.
- Don't exempt the library in `forbid:`: its added import lines are still scanned.
