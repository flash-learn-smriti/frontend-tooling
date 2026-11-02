---
id: 02-06
title: "Run test files at the chain base in a throwaway extract"
packages: [tool/agentctl]
tdd: strict
decisions: [D27]
read: []
files:
  - tool/agentctl/lib/src/gates/domain/base_tests.dart
  - tool/agentctl/lib/src/gates/data/archive_base_tests.dart
stubs: |
  // lib/src/gates/domain/base_tests.dart
  /// Test runs at a commit other than the working tree's.
  abstract interface class BaseTests {
    /// Runs [files] (package-relative test files by package dir) as they
    /// were at [base], in a tree extracted to [dir] and removed afterwards.
    Future<Map<String, TestRun>> runAtBase(
      Workspace ws,
      String base,
      String dir,
      Map<String, List<String>> files,
    );
  }

  // lib/src/gates/data/archive_base_tests.dart
  @Injectable(as: BaseTests)
  class ArchiveBaseTests implements BaseTests {
    @override
    Future<Map<String, TestRun>> runAtBase(
      Workspace ws,
      String base,
      String dir,
      Map<String, List<String>> files,
    ) => throw UnimplementedError('tdd-stub');
  }
tests:
  - file: tool/agentctl/test/gates/data/archive_base_tests_test.dart
    cases:
      - "runAtBase runs each package's files from that package's dir in the extract (A26)"
      - "the extract holds the base's version of a file changed since (A26)"
      - "the workspace's package config and each member's workspace_ref.json are copied in (A26)"
      - "the extract is removed afterwards, also when a run throws (A26)"
exemplar: tool/agentctl/test/workspace/data/repositories/git_repository_changes_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos lib && dart test test/structure_test.dart test/gates/data/archive_base_tests_test.dart"
forbid: ['\bprint\(', 'worktree']
commit: "feat(agentctl): run test files at the chain base"
---
# 02-06 · Base runs

Part of [[specs/agentctl_amend_spec/plan|plan]] · [[specs/agentctl_amend_spec/notes/base_failures|base failures]].

## Goal

The chain gate can ask how a failing test did at the chain base, from inside the gate sandbox,
where the git directory is read-only, and without touching the chain's worktree (A26).

## Do

- `lib/src/gates/domain/base_tests.dart`, a new file: the `BaseTests` interface of the stubs.
- `lib/src/gates/data/archive_base_tests.dart`, a new file: `ArchiveBaseTests`. Through
  `ws.shell`, from `ws.root`: `rm -rf <dir>`, `mkdir -p <dir>`,
  `git archive --format=tar -o <dir>.tar <base>`, `tar -xf <dir>.tar -C <dir>`, then remove the
  tar. Git only reads objects here.
- Through `ws.files`, copy `.dart_tool/package_config.json` and, for each workspace member that
  has one, `<member>/.dart_tool/pub/workspace_ref.json` into the extract. Then, per package,
  `runFlutterTests(Workspace(dir, ws.shell, files: ws.files), pkg, files[pkg]!)`. In a
  `finally`: `rm -rf <dir>`.
- Regenerate and commit the DI config (`dart run tool/agentctl/bin/gen.dart tool/agentctl`).
- Tests on a `Fixture`, with a small `FlutterShell` subclass in the test file as the workspace's
  shell: git, tar and rm run for real, the test runs are faked. The subclass records each test
  command's `cwd` and reads the extracted file while the run happens, and can throw.

## Don't

- Don't use `git worktree`: it writes the git directory, which the gate sandbox mounts read-only.
- Don't run `pub get` in the extract: the copied package config is all it gets (D27).
- Don't use `File` or `Directory`: `structure_test` keeps them in `lib/src/workspace/data/`.
