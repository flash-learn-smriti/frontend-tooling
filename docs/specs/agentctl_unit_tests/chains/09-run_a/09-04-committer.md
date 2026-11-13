---
id: 09-04
title: "Committer"
packages: [tool/agentctl]
tdd: characterize
decisions: [D2, D15, D16]
read: []
files: []
tests:
  - file: tool/agentctl/test/chain/presentation/run/committer_test.dart
    cases:
      - "refreshCommits stores the trailer commits since the merge-base of HEAD and the base ref (A17)"
      - "a red phase commit with a pending golden image throws a Halt at the step naming the image and never commits (A17)"
      - "a snap phase commit takes a pending golden image (A17)"
      - "commitPhase sends the override reason as the Override trailer, then clears it and current.json, refreshes the commits, pushes the branch and returns the sha (A17)"
      - "a Halt from the commit propagates with current.json kept and nothing pushed (A17)"
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/chain/presentation/run/committer_test.dart"
forbid: ['\bprint\(']
forbid_tests: ['chainFixture\(', 'chainRun\(', 'Fixture\.create\(', 'IoShell\(', 'Directory\.systemTemp', '\bProcess\.']
commit: "test(agentctl): unit tests for the Committer"
---
# 09-04 · Committer

Part of [[specs/agentctl_unit_tests/plan|plan]] · [[specs/agentctl_unit_tests/notes/run_unit|RunUnit harness]] ·
[[specs/agentctl_unit_tests/notes/unit_replacement|unit replacement]].

## Goal

What each phase commit carries and refuses is pinned on Committer over a mocked repo (A17).

## Do

- `committer_test.dart`: Committer (`lib/src/chain/presentation/run/committer.dart`, constructor
  :19) from a `RunUnit`'s `ctx`, `store`, `ws`, `paths`; `git` a MockGitRepositoryInterface
  (`out(['merge-base', 'HEAD', 'origin/feat-topic'])`), `repo` a MockRepo (`pending`,
  `commit`, `push`, `commitsSince`), `launcher` a `MockSandboxLauncher`.
- Stub `repo.pending()` in every case (the codegen check calls it first): a
  `packages/demo/test/goldens/linux/tile.png` change for the golden cases, otherwise one lib file.
- `current.json` is `InProgress.save(u.paths.inProgress, …, files: u.files)` before the call;
  the override reason is `u.store.update((s) => s.copyWith(overrideReason: 'flaky'))`.
- Every case passes on today's code.

## Don't

- Don't change any `lib/` file; a case that fails is a finding to report.

## Replaces

- `test/e2e/run/committer_test.dart` "a clean run commits every phase boundary with trailers" → case 4 (and smoke `test/e2e/happy_path_test.dart`)
- `test/e2e/run/committer_test.dart` "the secret scan a secret an agent wrote into a test halts the phase commit without a report that carries it" → case 5 (and `test/workflow_git_test.dart` "Repo.commit secret scan halts on a secret in a new file, naming file and key only")
- `test/e2e/run/committer_test.dart` "the secret scan a finding that carries a secret is posted redacted and recorded" → `test/secrets_test.dart` "RedactingGitHub redacts every write that carries text and records each"
- `test/e2e/phases/snap_phase_test.dart` "a step that declares goldens halts when a golden image changes outside snap" → cases 2, 3
- `test/e2e/run/wrap_up_test.dart` "run telemetry a halt writes the run note to the state dir, which no commit holds" → case 2 (and 09-07, 10-03)
- `test/e2e/gates/gate_runner_test.dart` "a one-shot gate override skips the halted unit's gate once and records it" → case 4 (and 06-01)
- case 1 pins what every end-to-end run did at preflight.
