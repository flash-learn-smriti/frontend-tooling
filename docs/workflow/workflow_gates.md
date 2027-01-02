---
title: Gates
aliases:
  - gates
  - gate verdicts
tags:
  - workflow
status: current
related:
  - "[[agentic_workflow]]"
  - "[[workflow_chain_run]]"
  - "[[workflow_resumability]]"
  - "[[workflow_enforcement]]"
---
# Gates

A gate is an `agentctl` command that checks one thing about the work and prints a pass/fail JSON verdict. The orchestrator, never a model, reads it and decides the next transition ([[agentic_workflow]]). Seven gates run per step or per chain (`red`, `green`, `snap`, `polish`, `check`, the chain gate, `bench`), `quick` judges a review fix and `docs-check` guards the vault (links to the host's `agentctl.external_notes` are not checked). Gates run in the gate sandbox ([[workflow_enforcement]]), and the unit's phase commit follows a green verdict ([[workflow_chain_run]]).

A red verdict goes to the fixer of its phase on the ladder, with the verdict and the work so far in a fresh session. Where a failure is listed below under *halts*, no agent can fix it: the run stops and a human acts ([[workflow_resumability]]). Any gate that times out twice, or reaches for pub.dev twice, halts too. A human may overrule one gate verdict once: [[workflow_resumability]] has the command and its limits.

## red

`agentctl red` (the test-writer's gate) checks that the step's planned tests compile and that every planned case exists. Each case must fail, except the ones the step names in `passes_at_red:`, and fail for the right reason: a stub or an assertion, not the test's setup. The stubs must be present, and for `goldens:` the package's `dart_test.yaml` must declare the `golden` tag. The touched test files are also linted for `smriti/duplicate-test-double` ([[testing#Lint rules]]).

Verdict keys:

- `already_passing` lists a case that passes before any implementation.
- `wrong_reason` lists a case that fails on its setup (a missing mocktail fallback or stub, a GetIt registration, a localization delegate, a theme extension, a provider, a pending timer), with a hint for the fix. Kind `tautology` lists a failing case whose only failure is an assertion that never touches the subject, or that compares two calls of the subject ([[testing#Tautologies]]).
- Subject doubles fail the red gate: a test file that mocks, fakes or implements a subject type named in the step's `stubs:` is reported with the type and line, and so is a case that never constructs or calls a real subject.
- `unclassified` lists a failure no pattern knows. It is accepted and reported.
- `golden_setup` lists a golden whose package does not declare the `golden` tag.
- `duplicate_doubles` lists each redeclared shared test double.

An integration file runs alone on a virtual display, each top-level case in a process of its own ([[workflow_enforcement#Device tests]]); a failed `expect` there counts as a failing case like any other. When the display can't start, the verdict carries `display_unavailable` (the reason) and the run halts with no fixer: a human fixes the machine (`mise run doctor`) and re-runs.

`red --fix` (a test corrected after a ruling) and `tdd: characterize` judge neither reason nor passing cases. A `characterize` step needs every case to pass and no `lib/` file to change; a failing case there is a found bug and halts. A `tdd: none` step has no red phase.

## green

`agentctl green` checks that the planned tests pass, that no test file changed since red (a `red-fix` or `human` commit excepted; `tdd: refactor` steps are judged by `check` instead), that no stub is left, and that the step's `verify` commands pass. Before it judges, green runs `dart fix --apply` and `dart format` on the step's changed non-test Dart files (red does the same for tests and lib stubs). Once everything else passes, green also fails on `outside_files`, `forbidden`, `stub_drift` and `outside_tests` (and always checks `postconditions`), so the implementer fixes them on its ladder. `agentctl precheck <topic> <step>` runs these five diff-only verdicts without tests. Under self hosting green takes the trusted config through `--config`. A `-d linux` verify command and an integration file run on the same virtual display, and green may run a device file twice (once as a planned test, once as `verify`). Both fail with `display_unavailable` and halt without a fixer when the display can't start.

## snap

`agentctl snap` renders the declared goldens, compares them once more (a stable render), and runs every other golden in the step's packages: none may have changed. It runs only for steps with `goldens:`. No agent is involved. **A failure always halts**, since whether a visual change is intended is a human's call.

## polish

`agentctl polish` runs format and `dart fix`; `polish --verify` then checks that analyze, the import boundaries and the custom rules ([[code_style#Custom lint rules]]) are clean, that the code is formatted, that the step packages' tests pass, that test names and assertion counts are unchanged and that no new `// ignore:` appeared. A diagnostic the step lists under `carries:` (exact rule and file, [[planning#Step files]]) is accepted and reported under `carried` in the verdict. The `lint-fixer` runs only when diagnostics remain.

## check

`agentctl check` is the last gate of a step. It checks:

- every planned case exists by name (`missing_cases`); a name split into adjacent literals counts, and so does a case the scan cannot name when a run of its file reports it, as at red;
- the files the step's agents changed lie in its packages (`outside_packages`). The judge is the agents' net change, not a human's fix commit, the protected paths or the sandbox's placeholder files ([[workflow_decisions#W65: Gates judge the agents' work; a human may overrule one verdict once|W65]]);
- the hand-written `lib/` files changed lie in the step's `files:`, when it lists any (`outside_files`);
- no pubspec was edited (`pubspec_edits`);
- the step's `forbid:` and `forbid_global:` patterns are absent from the added `lib/` lines (`forbidden`; `forbid_tests:` covers `test/` too);
- only the declared goldens' images changed (`undeclared_images`);
- the tests are unchanged since red, or since a later `red-fix` or `human` commit (`test_drift`);
- the step packages' `AGENTS.md` and `README.md` that exist pass `ws lint --file`, so `smriti/agents-symbols` and `smriti/ponytail-known-gaps` findings reach the fixer in-step (`package_docs_lint`);
- `postconditions`, `stub_drift` and `outside_tests` also hold (see the `planning` guide).

`check` runs every verdict again, so a skipped or overridden green is still caught. A `tdd: refactor` step is instead judged on `lost_cases`, `weakened_tests` and `failing_cases`.

**Halts without a fixer:** `outside_packages`, `undeclared_images`, `lost_cases`, `weakened_tests` and `pubspec_edits`, because a fix would commit outside the step, touch a golden, or let an agent decide that a case or an assertion can go. Everything else goes to the `fixer`: `forbidden`, `missing_cases`, `test_drift`, and also `failing_cases` (a refactor broke a test) and `outside_files` (undo the change, or dispute it if the step forces it). The fixer's dispute is arbitrated. A green check commits the step as done. The chain gate fixer's brief lists the `deferred` polish ledger rows ([[workflow_disputes#Other disputes]]) to resolve.

## chain gate

`agentctl chain-gate` is the workspace gate of a host without `platforms:`, run after the last step ([[workflow_decisions#W57: Format 1 and the old workflow are retired|W57]]). With `platforms:` the chain gate runs in tiers instead ([[#Platform tiers]]). It checks that every package's tests pass, `just lint` and the format check are clean, the docs check passes, and the diff coverage of the chain's changed non-generated `lib/` lines is at least 90 %. Under self hosting it runs more: [[workflow_self_hosting#Chain gate]].

Before the workspace gate, each added block of at least `clone_min_lines` normalised lines (identifiers kept; whitespace, comments and directives dropped) that repeats a block in the same package (scope `clone_packages`, both in `tool/agentctl/config.yaml`) goes to a `fixer` as a `convention` finding under the review stage `clone`. An unfixed one is deferred ([[workflow_review#Deferral]]), never a halt.

Each package is tested once, and the packages the chain touched are covered in the same run. The first run of a chain tests every package (`--no-cache`). A re-run (after a fixer, a review fix or a halt) skips a package whose inputs are what they were when it last passed: its files, those of the workspace packages it depends on, the lockfile, the lint config, the app fonts and agentctl's config ([[workflow_decisions#W71: The chain gate tests each package once and skips a package whose inputs did not change|W71]]). Only passes are cached, per chain, in the state dir. Lint, format and docs always run.

A `dart test` coverage run goes at most two suites wide, and if it is still running 30 s after its reporter's `done` event it is killed and that event's `success` is its verdict. At the default concurrency the VM service can reset a suite's connection, so the suite fails to load and its isolate never closes (`_dartCoverageConcurrency` in `flutter_tests.dart`).

Verdict keys:

- `cached` lists the packages skipped, and `packages_run` counts the ones run. The ledger's gate record holds both counts.
- `failing_packages` lists each failing package with its failing tests.
- `failing_at_base` lists the failing tests that also fail at the chain base. They predate the chain, so they are reported and fail nothing.

A red gate that is only failing tests gets one `fixer` per failing package, told that package's failures. Anything still red goes to a workspace-wide `fixer` on the ladder. A failure reaching for pub.dev means stale dependency resolution, never the code: the orchestrator resolves dependencies and runs the gate once more before any agent, and a second such failure halts.

**Halts without a fixer:** a red `tool/agentctl` when the run is not self hosting, since no agent may write it then. The phase commit carries `Agent-Phase: chain-gate`.

### Platform tiers

A host whose `tooling.yaml` has `agentctl: platforms:` runs the chain gate in four tiers, in order. A red tier goes through its own fixer ladder ([[workflow_ladder]]); a tier still red after the ladder halts the chain and no later tier runs. Each tier commits its own phase (`Agent-Phase:` is the tier's key), so a resumed run skips the tiers already committed and runs the rest.

| Tier | Phase | Runs | Where |
| --- | --- | --- | --- |
| 1 | `chain-lint` | the static checks: `lint`, `format`, `docs` | sandbox |
| 2 | `chain-gate` | `chain-gate --skip-static` (the linux tests, coverage, `agentctl_coverage`) and `remote-tests` at the same time, merged into one verdict | sandbox and direct |
| 3 | `platform-builds` | every `platforms.builds` entry: local ones one after another, remote ones concurrently with them | direct |
| 4 | `route-walk` | every `platforms.route_walk` entry on its host, concurrently | direct |

The tests tier keeps the phase name `chain-gate`, so a chain committed before the tiers existed still counts as tested, and as lint-green. Without `platforms:` the chain gate is the one `chain-gate` tier with the static checks included, as before.

**Broken gates.** A tier's first run that exits with neither 0 nor 1 (a crash, not a verdict) halts the chain with "could not run" and the gate's JSON as details; no ladder runs. A tier that is merely red climbs its ladder as before. A leg of the tests tier that throws, or a build or the route walk whose runner throws, is a failed check with the error in its `details`; the other checks still report. Merged exits: a leg that exited 1 makes the tier exit 1, even when the other leg crashed or timed out; otherwise a timeout beats a crash, and the larger code wins. A broken leg's error (its `error` key, or the tail of its output) is named in the merged summary and set as `error`.

**Fixer feedback.** A failing platform check puts the tail of its output in the gate's JSON `details`, keyed by check (`test:win`, `build:windows`, `route-walk:win`). `GateResult` writes `details` into the verdict, and the fixer receives the verdict as feedback, so the failing host's output reaches the fixer. The rerun hints ws_runner prints under a failing package (`re-run:`, a bundle that did not compile and its files, `…and N more`) are not test names. The remote tests tolerate CRLF output, as `ssh -tt` produces.

**Restore notes.** A restore note from a remote checkout (a stash pop or a checkout that failed) goes into the gate's `details` under `restore:<host>` and into the summary as `restore notes on <host>`. It does not flip `ok`, but it is never silent.

**Re-verification.** A fixer rung on a source tier (`chain-gate`, `platform-builds` or `route-walk`) means the static and test tiers may have drifted from the platform code the fixer touched. After the last tier the chain runs `chain-lint` and `chain-tests` again under the phases `chain-recheck-lint` and `chain-recheck-tests`. The recheck runs only when a source tier committed with a `Rung` trailer, in this run or an earlier one; a chain with no such rung has no recheck. Each recheck phase is committed like the others, and `chainTiersDone` requires the recheck phases once a source has a rung, so a resumed run skips the committed ones and `nextUnit` never names a tier that is already committed.

**Deadlines.** `platform-builds` shares one deadline (`platform_gate_minutes`) across its local builds: each local build gets the time left, and one that starts past the deadline is failed as `skipped: platform-builds deadline reached`. The remote builds start at once with the whole budget. The commands read the budgets from `config.yaml`.

**Snapshot race (limitation).** The remote snapshot is taken while the sandboxed linux leg of the tests tier may still write files (coverage, reports). Paths git ignores are left out of the snapshot, but a file the leg writes that is not ignored can reach the remote checkout.

**Security.** Platform tiers run agent-authored code outside the sandbox. Local builds run the worktree's gradle, CMake and `build_runner` with network access and the user's home directory. Remote hosts run tests, builds and the route walk in the user's own checkouts. So the protected paths (`agentctl: protected:` in the host's `tooling.yaml`) should cover the build scripts the user does not want an agent to change.

**Unsandboxed tiers.** The gate sandbox has no network and hides `/home`, so ssh and the platform SDKs (gradle, pub) cannot run in it. `remote-tests`, `platform-builds` and `route-walk` run as direct commands (`DirectGates`: the same binary, arguments and environment, through the workspace shell with the gate's timeout). Tier 2's linux leg stays sandboxed. `TieredGates` routes each gate name and runs the tier 2 composite.

**Remote checkouts.** The remote tiers use the user's own checkouts on the platform hosts, not copies, and leave them as they were found (`RemoteCheckout`):

1. snapshot the worktree, committed or not, including untracked files, into a commit made with a temporary index;
2. push it force to `refs/agentctl/gate` on the host (no branch is touched);
3. record the host's HEAD; if its tree is dirty, `git stash push -u`; detach to the snapshot;
4. run the command;
5. always, even on failure: check out the recorded HEAD and `git stash pop` if step 3 stashed. A restore failure goes into the gate's `details` and does not flip `ok`.

**Unreachable hosts.** An ssh that fails with its own error (exit 255) or times out (`ConnectTimeout=15`, `BatchMode=yes`) is retried once after 30 s. Still unreachable, the gate reports `"unreachable": [<host>]` with `ok: false`, and the chain halts with an infrastructure halt before any fixer runs: no agent can wake a machine. Rerun `just chain` once the host answers.

**Configuration** (`tooling.yaml` → `agentctl:` → `platforms:`, read into `HostProfile.platforms`):

```yaml
agentctl:
  platforms:
    hosts:
      mac: {ssh: mac, shell: zsh, dir: Projects/smriti-mono/frontend}
      win: {ssh: win, shell: pwsh, dir: Projects/smriti-mono/frontend}
    tests: [mac, win]
    test_command: just test
    builds:
      - {name: web, run: just build-gate web}
      - {name: linux, run: just build-gate linux}
      - {name: windows, host: win, run: just build-gate windows}
    route_walk:
      - {name: web, run: just SIZES=desktop route-walk-web}
      - {host: win, run: just route-walk}
      - {host: mac, run: just route-walk}
```

- `dir` is relative to the remote home. A `zsh` host runs `zsh -lic` (a login shell, so mise puts the tools on PATH); a `pwsh` host runs `mise exec -- pwsh` through `-EncodedCommand`, since Windows PowerShell 5.1 is what ssh lands in.
- A build or a route walk without `host` runs locally in the worktree. `route_walk` is one entry or a list of them, at most one per host. A named walk reports `route-walk:<name>`, except the legacy name `route-walk` uses the host name (or `local`); an unnamed walk uses the same legacy label. Labels must be unique across walks.
- An unknown host name, missing `run`, or empty route walk `name` is a config error thrown at load.
- `platform_gate_minutes` in `config.yaml` bounds `remote-tests`, `platform-builds`, `route-walk` and `chain-tests`; `chain-lint` and `chain-gate` keep `workspace_gate_minutes`.

**Fixer briefs.** A red check named `test:<host>`, `route-walk:<label>` or `build:<name>` that ran remotely gets a section "Reproduce on other hosts" that names the exact ssh command rerunning that command on that host. The fixer runs on Linux and may ssh to the host to rerun one test.

## quick

`agentctl quick <topic> --since=<head>` judges one review fix. The changed packages must analyze clean and pass their tests, and no test may be removed or weakened. Its flags:

- `--since` is the head before the fix; the packages changed since it are the ones judged.
- `--require-new-test=<package>` is added for a correctness or spec finding in `lib/`. The fix fails with "no test was added for the fix" unless the package gained a test declaration.
- `--allow-removed=<file>` names a JSON list of test names or test file paths that the finding's `remove_tests` allows removing, when deleting or renaming them is the fix. The gate ignores exactly those removals and the assertions they took.

A fixer that cannot satisfy `quick` by its last rung does not halt the run: the finding is deferred to the human reviewer ([[workflow_review#Deferral]]).

## bench

`agentctl bench` is report-only and involves no agent. It runs every package's `benchmark/*_benchmark.dart`, one package and one file at a time (`--concurrency=1`), because benchmarks that share the CPU read slower than their baseline. Each benchmark prints its medians per run: time and, on Linux, instructions, cycles, CPU time, page faults and peak memory.

The medians are compared against the committed `benchmark/baseline.json`. A benchmark is marked when it takes over 25 % more time or peak memory, or over 5 % more instructions, and by more than the baseline's own runs were apart. The gate also names benchmarks that are in the baseline but did not run, and packages whose baseline comes from another CPU, OS or SDK version.

The table goes into the chain PR and never fails anything. It is kept in the state dir, not committed, because a timing describes the machine and not the code. Only a human writes the baselines: `just bench-baseline` runs everything three times and records the median, the spread between the runs and the machine (`--runs` changes the count). A baseline in the older format of name and time is still read.

## docs-check

`agentctl docs-check` (`just docs-check`) checks the `docs/` vault: folders, frontmatter, unique note names, links and headings, and retired paths ([[documentation]]). It is also one of the chain gate's checks.

## In the code

- Gate classes in `gates/presentation/`: `red_gate`, `green_gate`, `snap_gate`, `polish_gate`, `check_gate`, `quick_gate`, `workspace_gate` (the chain gate), `bench_gate` and `docs_check`. The commands are in `gates/presentation/commands/`.
- `GateRunner` runs a gate, repeats it once after a timeout or a pub.dev failure, and spends a human override (`GateOverride`).
- `CheckPhase._humanOnlyCheck` lists the check halts without a fixer; `humanOnlyFailures` (`gates/domain/human_only_failures.dart`) lists the chain gate's.
- `ChainGate.greenOrFix` runs the chain gate and its fixers; `ChainGate.runBench` runs bench.

## Why

- A gate is code, so a model never decides a transition ([[agentic_workflow]] requirement 1).
- Gates judge the agents' work, and a human may overrule one verdict ([[workflow_decisions#W65: Gates judge the agents' work; a human may overrule one verdict once|W65]]).
- The red gate rejects tests that pass or fail on their setup ([[workflow_decisions#W66: The red gate rejects tests that pass or fail on their setup|W66]]).
- The chain gate tests each package once and caches passes ([[workflow_decisions#W71: The chain gate tests each package once and skips a package whose inputs did not change|W71]]).
