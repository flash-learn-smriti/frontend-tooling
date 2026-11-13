---
id: 01-03
title: "A number from frontmatter"
packages: [tool/agentctl]
tdd: strict
decisions: [D12]
read: []
files:
  - tool/agentctl/lib/src/spec.dart
stubs: |
  // lib/src/spec.dart — the floor of docs/specs/<topic>/requirements.md, null when absent
  double? coverageFloorOf(Workspace ws, String topic) =>
      throw UnimplementedError('tdd-stub');
tests:
  - file: tool/agentctl/test/spec_frontmatter_test.dart
    cases:
      - "frontmatterNumber reads coverage_floor: 88.7 as 88.7 and 90 as 90.0 (A4)"
      - "an absent key, a quoted value or a word reads as null (A4)"
      - "a key outside the leading frontmatter reads as null (A4)"
      - "a number with a bare dot, 1. or .5, reads as null (A4)"
      - "coverageFloorOf reads docs/specs/<topic>/requirements.md's coverage_floor, and is null without the file or the key (A4)"
passes_at_red:
  - "frontmatterNumber reads coverage_floor: 88.7 as 88.7 and 90 as 90.0 (A4)"
  - "an absent key, a quoted value or a word reads as null (A4)"
  - "a key outside the leading frontmatter reads as null (A4)"
exemplar: tool/agentctl/test/chain/domain/chain_titles_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos lib && dart test test/spec_frontmatter_test.dart test/self_hosting_test.dart"
forbid: ['\bprint\(']
commit: "feat(agentctl): read a number from a spec's frontmatter"
---
# 01-03 · frontmatterNumber

Part of [[specs/agentctl_unit_tests/plan|plan]] · [[specs/agentctl_unit_tests/notes/coverage_floor|coverage floor]].

## Goal

The gate can read `coverage_floor:` from a requirements.md the way it reads `self_hosting:` (A4).

## Do

- `spec.dart`: `frontmatterNumber` (moved here from `estimates.dart` by hand, its callers
  unchanged) keeps the leading-frontmatter match; tighten its value line to is `^<key>:[ \t]*(\d+(\.\d+)?)[ \t]*\r?$` (multi-line, key escaped),
  parsed with `double.parse`; anything else is null. A doc comment in `frontmatterFlag`'s style.
- `coverageFloorOf`: the path is `'${Plan.dirOf(topic)}/requirements.md'`; `ws.exists`, then
  `frontmatterNumber(ws.read(path), 'coverage_floor')`.
  Its case runs over `Workspace('/w', RecordingShell(), files: MemoryFileStore())`.
- Tests: `'---\ncoverage_floor: 88.7\n---\n# x\n'` → 88.7; `coverage_floor: 90` → 90.0;
  `coverage_floor: "88.7"`, `coverage_floor: high` and no key → null;
  `'---\ntopic: t\n---\ncoverage_floor: 88.7\n'` → null; `coverage_floor: 1.` and `.5` → null
  (the old `[0-9.]+` + `tryParse` read them as 1.0 and 0.5, so that case is the red one).

## Don't

- Don't change `frontmatterFlag` or `selfHostingAtHead`.
