---
tags:
  - spec-note
topic: agentctl_constraints
kind: behaviour
id: A5
---
# A5 · a solve failure names what pins the package

Given a workspace whose root `pubspec.yaml` lists members `packages/demo` and `packages/b` and has `dependency_overrides: {analyzer: ^13.3.0}`, `packages/b` lists `path: ">=1.8.0 <1.9.2"`, and `pub add path:^1.9.2` in `packages/demo` exits 65 with `Resolving dependencies...` then `Because b depends on path >=1.8.0 <1.9.2 and demo depends on path ^1.9.2, version solving failed.`, when the applier fails, then:

- it returns a `GateFailure` whose message is `dart pub add failed in packages/demo: ` followed by the [[specs/agentctl_constraints/notes/conflict_report|conflict report]], whose pins list holds the `packages/b` line and no `packages/demo` or `analyzer` line, and whose `isTransient` is false, also when pub's output contains `503`;
- the pubspecs and `pubspec.lock` are as before the call.

Given no other pubspec lists `path`, the report says the conflict is transitive. Given output without a `Because` line, the report carries pub's last 15 lines. Given 60 lines from `Because` on, it carries the first 40 of them.

## Decisions

D4, D5, D9, D14.
