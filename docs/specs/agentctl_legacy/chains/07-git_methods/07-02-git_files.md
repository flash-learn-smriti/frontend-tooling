---
id: 07-02
title: "showFile and listFiles"
packages: [tool/agentctl]
tdd: strict
decisions: [D10, D19]
read: []
files:
  - tool/agentctl/lib/src/workspace/domain/repositories/git_repository_interface.dart
  - tool/agentctl/lib/src/workspace/data/repositories/git_repository.dart
stubs: |
  // lib/src/workspace/domain/repositories/git_repository_interface.dart — each also overridden in
  // lib/src/workspace/data/repositories/git_repository.dart, throwing UnimplementedError('tdd-stub')
  Future<Either<Failure, String?>> showFile(String rev, String path);
  Future<Either<Failure, List<String>>> listFiles(List<String> paths);
tests:
  - file: tool/agentctl/test/workspace/data/repositories/git_repository_changes_test.dart
    cases:
      - "showFile answers a file's text at a revision, not the working tree's (A7)"
      - "showFile answers null for a path the revision lacks (A7)"
      - "listFiles lists tracked and untracked files under the paths, unquoted, and leaves ignored ones out (A8)"
      - "listFiles with no paths lists the whole tree (A8)"
      - "listFiles outside a repository is a gate failure starting git ls-files failed (A8)"
exemplar: tool/agentctl/test/workspace/data/repositories/git_repository_refs_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/workspace/data/repositories/git_repository_changes_test.dart"
forbid: ['\bprint\(']
commit: "feat(agentctl): git showFile and listFiles"
---
# 07-02 · showFile and listFiles

Part of [[specs/agentctl_legacy/plan|plan]] · [[specs/agentctl_legacy/notes/git_repository_interface|GitRepositoryInterface]] · [[specs/agentctl_legacy/notes/refactor_verify|refactor verify]] · [[specs/agentctl_legacy/notes/git_repository|GitRepository]].

## Goal

The git port shows a file at a revision and lists the tree (A7, A8).

## Do

- The interface and `GitRepository`: `showFile` and `listFiles`, as the note's table gives them.
- `test/workspace/data/repositories/git_repository_changes_test.dart`: the cases below, on A8's fixture (`.gitignore` holding `*.log`).

## Don't

- Don't quote or sort `listFiles`' entries: git's order, NUL-split.
