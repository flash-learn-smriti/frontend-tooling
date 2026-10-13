---
id: 02-03
title: "Git repository: changes and added lines"
packages: [tool/agentctl]
tdd: strict
decisions: [D4, D5]
read: []
files:
  - tool/agentctl/lib/src/workspace/domain/repositories/git_repository_interface.dart
  - tool/agentctl/lib/src/workspace/data/repositories/git_repository.dart
stubs: |
  // add to GitRepositoryInterface, and to GitRepository as => throw UnimplementedError('tdd-stub');
  Future<Either<Failure, List<Change>>> changesSince(String rev);
  Future<Either<Failure, List<Change>>> uncommitted();
  Future<Either<Failure, List<Change>>> changesIn(String commit);
  Future<Either<Failure, List<Change>>> trackedChanges();
  Future<Either<Failure, List<Change>>> untracked();
  Future<Either<Failure, List<String>>> addedLines(String rev, {List<String>? dirs, bool Function(String path)? where});
tests:
  - file: tool/agentctl/test/workspace/data/repositories/git_repository_changes_test.dart
    cases:
      - "changesSince lists working-tree changes and untracked files against a revision (A4)"
      - "changesSince leaves out gate-ignored paths"
      - "changesIn lists a commit's changes against its first parent and none for a merge"
      - "trackedChanges and untracked split the uncommitted paths"
      - "addedLines returns lines added since a revision, untracked files included, generated files skipped"
      - "addedLines keeps only files under dirs and accepted by where"
exemplar: tool/agentctl/test/self_hosting_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/workspace/data/repositories/git_repository_changes_test.dart"
forbid: ['\bprint\(']
commit: "feat(agentctl): git repository changes and added lines"
---
# 02-03 · Git repository: changes and added lines

Part of [[specs/agentctl_repo/plan|plan]] · [[specs/agentctl_repo/notes/git_repository_interface|GitRepositoryInterface]].

## Goal

The change lists of [[specs/agentctl_repo/notes/git_repository_interface|GitRepositoryInterface]] as `Either`, equal to today's `Git` results.

## Do

- Copy the logic of `changesSince`, `uncommitted`, `changesIn`, `trackedChanges`, `untracked` and `addedLines` from `lib/src/git.dart`, parsing the same `-z` output into `Change`.
- A failing git command inside one of them returns its `Failure.gate` (the `out` text).
- `addedLines` reads untracked files through `ws.exists`/`ws.read` as today.

## Don't

- Don't change `lib/src/git.dart`.
- Don't add `--find-renames`: today's `--no-renames` stays.
