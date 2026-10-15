---
id: 05-04
title: "ForbidRule entity and parser"
packages: [tool/agentctl]
tdd: strict
decisions: [D16, D28]
read: []
files:
  - tool/agentctl/lib/src/gates/domain/entities/forbid_rule.dart
  - tool/agentctl/lib/src/config.dart
stubs: |
  // tool/agentctl/lib/src/gates/domain/entities/forbid_rule.dart — freezed; config.dart exports it
  @freezed abstract class ForbidRule with _$ForbidRule {
    const ForbidRule._();
    const factory ForbidRule(String pattern, String why) = _ForbidRule;
    RegExp get regExp => throw UnimplementedError('tdd-stub');
    static List<ForbidRule> load(Workspace ws, {ConfigReader? read}) => throw UnimplementedError('tdd-stub'); // shim
  }
  Either<Failure, List<ForbidRule>> parseForbidGlobal(Object? node) => throw UnimplementedError('tdd-stub');
tests:
  - file: tool/agentctl/test/gates/domain/entities/forbid_rule_test.dart
    cases:
      - "parseForbidGlobal of null is empty and of a list of pattern/why maps is the rules in order (A11)"
      - "a node that is not a list fails with 'tool/agentctl/config.yaml: forbid_global is not a list' (A11)"
      - "an entry missing or blank in pattern or why fails naming the index and key word for word (A11)"
      - "a pattern that does not compile fails with the RegExp message word for word (A11)"
      - "ForbidRule.load reads the worktree file through the shim and is empty without one (A11)"
passes_at_red: []
exemplar: tool/agentctl/test/core/failure_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/gates/domain/entities/forbid_rule_test.dart test/config_test.dart"
forbid: ['\bprint\(', 'throw GateError']
commit: "feat(agentctl): ForbidRule entity and parser"
---
# 05-04 · ForbidRule entity and parser

Part of [[specs/agentctl_filesys/plan|plan]] · [[specs/agentctl_filesys/notes/forbid_rule|ForbidRule]] · [[specs/agentctl_filesys/notes/config_repository|ConfigRepository]] · [[specs/agentctl_filesys/notes/config_reader|ConfigReader]].

## Goal

`forbid_global` rules are a freezed entity with a pure parser carrying today's texts (A11).

## Do

- `forbid_rule.dart` per `stubs:` (positional `pattern`, `why` as today, so `ForbidRule('a', 'b')` call sites compile); `parseForbidGlobal` is today's `load` + `_parse` from the node on, returning `Left(Failure.parse('tool/agentctl/config.yaml', …))`. Generated part committed.
- The `load` shim: `configText`, `loadYaml`, `parseForbidGlobal(root?['forbid_global']).orThrow()`.
- `config.dart`: delete `ForbidRule`; export the entity file.

## Don't

- Don't add the `export` to `config.dart` while it still declares the class (an export conflict): the test-writer imports the entity file directly at red, and the implementer deletes the old class and adds the export in the same green edit.

- Don't compile the regex lazily differently: `regExp` is a getter building `RegExp(pattern)` as today and the parser probes it once.
