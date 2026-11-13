---
tags:
  - spec-note
topic: agentctl_unit_tests
kind: component
---
# Preflight unit setup

The shared setup of the six Preflight unit test files (chain 11): Preflight built over a
[[specs/agentctl_unit_tests/notes/run_unit|RunUnit]] with every git-facing collaborator mocked
and a plan seeded in memory. Written by 11-01 as `tool/agentctl/test/support/preflight_unit.dart`;
the later steps import it and add only what they need.

## Facts

- `PreflightUnit({int chainNumber = 1, bool selfHosting = false, bool retry = false,
  GateOverride? gateOverride, TrustedRoot? root, Board? board, int chains = 1})` holds a `RunUnit`
  `u`, the mocks `git` (`MockGitRepositoryInterface`), `repo` (`MockRepo`, whose `gitRepository`
  getter returns `git` — `restack`, `HaltState.read` and `featureStartedAt` reach git through
  it), `committer` (`MockCommitter`), `dependencies` (`MockDependencies`), `reporter`
  (`MockGitHubReporter`, `renderBody` → `'body'`), the fakes `github` (`FakeGitHub`) and the
  board, and `Preflight preflight` built from them with a real `RunSupport(…, infra:
  InfraRetry(clock: u.clock))` and `configFiles: IoConfigFiles(u.files)` (memory, despite the name).
- `PreflightUnit` seeds under `/w`: `docs/specs/topic/requirements.md` (frontmatter with
  `self_hosting:` as given and the `**GitHub issue** | [#7](…)` row), `plan.md` (`plan2` from
  `test/_fixture.dart`), each chain's step files (`stepFile(id:)`, `chains/0N-first/`),
  `packages/demo/pubspec.yaml`, `packages/demo/lib/demo.dart`, and
  `tool/agentctl/config.yaml` copied from the package (read the real file). Preflight replaces the
  store's plan with `Plan.load`, so the seeded files are what it runs on.
- `happy()` stubs the path every case but the one it breaks takes: `git.branch()` →
  `feat-topic`; `repo.pending()` → none; `git.run(['rev-parse', '--verify', '--quiet', …])` →
  not found; `git.out(['merge-base', …])` → `'base'`; `committer.refreshCommits()` with
  `thenAnswer` setting one commit in the store (so no start commit); `dependencies.resolve` →
  done; `git.out(['ls-tree', …])` → the same text before and after; every other repo or git
  call `preflight()` makes on that path (read them in `preflight.dart`: fetch, switch, push)
  → success. Each case overrides one stub.
- Halt memory: build a matching halt with `await HaltState.read(u.ws, repo, chain, key)` and save
  `HaltRecord(…)` with that state's head, tree and plan to `u.paths.halt('01')`.
- `stdout` lines Preflight writes are harmless; its `log` lines go to `u.log`.

## Decisions

D15, D21.
