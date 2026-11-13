---
id: 01-01
title: "DepEntry parses a deps: add: entry"
packages: [tool/agentctl]
tdd: strict
version: 0.76.0
decisions: [D6, D8, D17, D31]
read: []
files:
  - tool/agentctl/lib/src/plan/domain/entities/dep_entry.dart
stubs: |
  // lib/src/plan/domain/entities/dep_entry.dart
  @freezed
  abstract class DepEntry with _$DepEntry {
    const DepEntry._();
    const factory DepEntry({
      required String name,
      String? constraint,
      @Default(false) bool dev,
    }) = _DepEntry;
    /// `[dev:]name[:constraint]`; null for anything else.
    static DepEntry? parse(String raw) => throw UnimplementedError('tdd-stub');
    /// What `pub add` takes: `[dev:]name:constraint`, `any` for a bare name.
    String get descriptor => throw UnimplementedError('tdd-stub');
  }
tests:
  - file: tool/agentctl/test/plan/domain/entities/dep_entry_test.dart
    cases:
      - "parses collection:^1.19.0 into a name and a constraint, not dev (A10)"
      - "parses dev:mocktail:^1.0.0 and a bare dev:fuzz_support as dev entries (A10)"
      - "parses a range and any as constraints (A10)"
      - "returns null for path, git and hosted sources and the override: prefix (A10)"
      - "returns null for an invalid name or an unparsable constraint (A10)"
      - "descriptor keeps dev: and gives a bare name any (A1)"
exemplar: tool/agentctl/test/chain/domain/entities/finding_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos lib && dart test test/structure_test.dart test/plan/domain/entities/dep_entry_test.dart"
forbid: ['\bprint\(', 'pub_semver']
commit: "feat(agentctl): DepEntry parses a deps: add: entry"
---
# 01-01 · DepEntry

Part of [[specs/agentctl_dep/plan|plan]] · [[specs/agentctl_dep/notes/dep_entry|DepEntry]].

## Goal

A step's `deps: add:` entry parses into a name, a constraint and a dev flag, and renders as the
descriptor `pub add` takes (A1, A10).

## Do

- `tool/agentctl/pubspec.yaml`: version `0.75.0` → `0.76.0` (this chain's only bump; the trusted
  root still expects agents to make it).
- `lib/src/plan/domain/entities/dep_entry.dart`: `DepEntry` of the stubs, `parse` and
  `descriptor` exactly as the DepEntry note says (grammar, null cases, `:any` for a bare name).
- Regenerate and commit its freezed part (`dart run tool/agentctl/bin/gen.dart tool/agentctl`
  from the repo root).
- Tests use these inputs: `foo:{path: ../foo}`, `foo:{git: https://x}`, `foo:{hosted: https://x}`,
  `override:foo:1.0.0` (null); `Foo`, `my-pkg`, `1abc`, `collection:^1.x`, `collection:` (null);
  `>=1.0.0 <2.0.0` and `any` as constraints of `collection`; descriptors of `dev:fuzz_support`
  (`dev:fuzz_support:any`), `design` (`design:any`) and `collection:^1.19.0` (unchanged).

## Don't

- Don't judge whether a name is a workspace or SDK package here; the shape rule does (01-03).
- Don't add a dependency (no `pub_semver`): the constraint grammar is a regex.
