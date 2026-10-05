---
tags:
  - spec
  - orchestrator-v4
topic: orchestrator_v4
area: speed
priority: P1
depends_on:
  - 01_remove_legacy
---
# 15. The chain gate tests each package once, and not again while nothing it depends on changed

Read `README.md` in this folder first, then the "Chain gate" paragraph of
`docs/workflow/workflow_chain_run.md`.

## What

1. The chain gate runs each package's tests **once**, collecting coverage in the same run for
   the packages the chain touched.
2. A package whose inputs are byte-for-byte what they were when it last passed is not re-run
   **(P)**.
3. `polish` and `polish --verify` become one gate invocation when `polish` leaves nothing to
   fix.
4. Preflight asks GitHub for the chain PRs once.

## Why

- Workspace gates took 257 of 785 active minutes in the measured chains. The chain gate never
  finished in under 3.4 minutes; with a fixer in the loop it reached 25.
- `workspaceGate` (`orchestrator_gates.dart`) runs `just test` over all packages, then
  `diffCoverage` runs `flutter test --coverage` again in every package the chain touched.
  Those are usually the largest suites, and they run twice.
- The gate runs again in full after each fixer attempt and after each review stage that fixed
  something: up to three or more full passes per chain, though a fix touches one or two
  packages.
- `phasePolish` runs the `polish` gate and then always `polish --verify`: two sandbox starts
  and two analyzer runs over the same packages when the first already came back clean.
- `restack`, `preflight`, `everyChainReady` and `featureRun` each call `findPr` once per
  chain, serially.

## How it works

### One test pass

Replace the `just test` call and the `diffCoverage` re-run inside `workspaceGate` with a loop
in Dart:

1. `testPackages(ws)`: workspace members (root `pubspec.yaml` `workspace:`) that have a
   `test/` directory, sorted. This is what `just test` iterates today.
2. `touched`: packages owning a non-generated `lib/` file changed since `base` (the logic at
   the top of `diffCoverage`).
3. For each package: `flutter test --no-pub --reporter json` with `gateTestEnv`, adding
   `--coverage` when the package is in `touched`. Parse with `TestRun.parse`.
4. `failing_packages` is built from the `TestRun`s (package dir → failing test names), in the
   shape `_onlyTestsFail` and `_fixPackages` already read. The `details['test']` text is the
   `rawTail` of each failing package.
5. Split `diffCoverage` into the diff part and `coverageFromLcov(ws, changed, lcovByPackage)`,
   which reads the `coverage/lcov.info` step 3 produced. A touched package whose tests failed
   is a coverage failure, as today.

`just test` itself is unchanged for humans. `failingPackages` (the text parser) is deleted
with its test once nothing uses it.

### Result cache **(P)**

A package's test result depends only on its inputs. New `lib/src/gate_cache.dart`:

- `inputHash(ws, packageDir)`: SHA-256 over, in sorted order, the path and content hash of
  every file (`git ls-files -z --cached --others --exclude-standard`) under:
  - the package directory,
  - every workspace package it depends on, transitively (`dependencies` and
    `dev_dependencies`; extend `directDependents`' pubspec reading into a
    `dependencyClosure`),
  - the shared inputs: root `pubspec.yaml`, `pubspec.lock`, `analysis_options.yaml`,
    `apps/smriti/assets/` (golden tests load the app fonts from there) and
    `tool/agentctl/config.yaml`.
- The cache lives in the state dir, `<state>/gate-cache/<chain>.json`:
  `{packageDir: {hash, coverage: bool, lcov: <saved copy path or null>}}`. Only **passes** are
  stored. The gate runs inside the sandbox, which hides the state dir: add an
  `AGENT_CACHE_DIR` variable to `run.sh`, bound read-write the way `AGENT_BIN_DIR` is bound
  read-only, and pass it from `SandboxedGates`.
- In the loop: if the package's current hash equals the cached one, and (it is not in
  `touched` or the cached entry has coverage), skip the run, reuse the saved lcov, and list
  the package under `cached` in the verdict. Otherwise run, and on a pass store the entry and
  copy `coverage/lcov.info` beside it.
- `chain-gate --no-cache` bypasses it. The **first** chain gate of a chain (no `chain-gate`
  commit yet and no gate record in the ledger for this chain) always passes `--no-cache`:
  rule 4 of `workflow_enforcement.md`, "chain end: every test", holds on a full run; only
  re-runs use the cache.

Lint, format, docs-check and motion-check still run in full every time: they are fast.

### One polish invocation

`polish` (`commands/polish.dart`) gains `--then-verify`: after format and `dart fix`, if
`_lintVerdict` is clean it continues straight into the `polishVerify` checks, reusing the
analyzer result, and returns the `polish-verify` verdict. If not clean it returns the `polish`
verdict as today (exit 1) and the orchestrator proceeds to the lint-fixer and
`polish --verify`.

`phasePolish` calls `polish --then-verify` first and only calls `--verify` separately after a
lint-fixer ran.

### One PR query

`GitHub.findPrs({required String headPrefix})`: one `gh pr list --state all --json … --search
"head:<prefix>"` returning every PR whose head starts with `feat-<topic>`. `restack`,
`preflight`, `everyChainReady` and `featureRun` take the map from one call per run phase
instead of calling `findPr` per chain. Keep `findPr` for single lookups.

## Tests

- `workspace_gate_test.dart`:
  - a touched package is run once, with `--coverage`; an untouched one once, without (assert
    through `_recording_shell.dart`);
  - a failing package appears in `failing_packages` with its test names;
  - coverage numbers equal the old implementation's on the existing fixture.
- New `gate_cache_test.dart`:
  - `inputHash` changes when a file in the package, in a dependency, or in a shared input
    changes, and does not when an unrelated package changes;
  - second gate run with nothing changed runs no `flutter test` and reports every package as
    `cached`;
  - changing `packages/core` re-runs every package that depends on it;
  - a failed package is never cached; `--no-cache` runs everything.
- `polish_test.dart`: clean `polish --then-verify` returns the verify verdict from one
  invocation; with a diagnostic it returns the polish verdict and exit 1.
- `run_chain_test.dart`: the first chain gate is invoked with `--no-cache`, later ones
  without; `phasePolish` on a clean step calls the gate once.
- `github_cli_test.dart` / `stack_test.dart`: `restack` over three chains makes one PR query.

## Acceptance

- On a real worktree, time the chain gate before and after on an unchanged tree: the first run
  is no slower than today's; the second completes in the time of lint, format and docs-check.
  Put both timings in the PR description.
- Diff coverage reported for an existing chain diff is identical before and after.

## Do

- Run packages serially, as today (a workspace run peaks near 15 GB; finding 23).
- Key the cache on content, never on commit ids or timestamps: fixers leave uncommitted
  changes between gate runs.
- Record in the ledger `gate` record how many packages ran and how many were cached.
- Update rule 4 of `workflow_enforcement.md` to state the first-run-full rule.

## Don't

- Don't cache failures, and don't cache lint, format or docs results.
- Don't share the cache between topics or chains.
- Don't skip the full first run "because the steps were green": per-step gates only ran the
  step's own package.
- Don't change `just test`'s output; humans and `CLAUDE.md` rely on its verdict block.
