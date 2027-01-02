# frontend-tooling

Developer tooling for the Smriti Flutter frontend, kept in its own repository so the tools and
the app are maintained separately. A standalone Dart pub workspace.

## Layout

| Path | What |
| --- | --- |
| `agentctl/` | the agent workflow CLI (`dart run agentctl/bin/agentctl.dart`) |
| `ws_runner/` | workspace runner: parallel test/lint across a host's packages (`ws_runner/ws.sh`) |
| `claude-marketplace/` | Claude Code marketplace `smriti`: plugins `agentctl` (plan skills, plan-critic agent) and `dart-lsp` |
| `scripts/` | one-off mock-migration helpers |
| `docs/` | the workflow docs, see `docs/home.md` |

## How the frontend consumes it

In `smriti-mono` this repo is the `tooling/` submodule, next to `frontend/`; the frontend finds it
at `../tooling`, or at `TOOLING_DIR` when set. CI clones this repo's `main`. The frontend calls
`<tooling>/ws_runner/ws.sh` and `dart run <tooling>/agentctl/bin/agentctl.dart` through its `just`
recipes, and registers the marketplace from `../tooling/claude-marketplace`.
The frontend's generated-file guard and post-edit lint and quality hooks live in `scripts/`. Its
`.claude/hooks/tooling_hook.sh` runs them from `TOOLING_DIR`, the nearest `tooling/` above the
checkout, or the clone `tool/tooling.sh` makes.

`pi/smriti-post-edit.ts` runs the same hooks under Pi, in `frontend/`, its worktrees and `tooling/`.
Install it once per machine, from this checkout:

```bash
ln -sfn "$PWD/pi/smriti-post-edit.ts" ~/.pi/agent/extensions/smriti-post-edit.ts
```

## Web route walks

The web runner requires Chrome and a compatible ChromeDriver on `PATH`. On Nix, enter
`nix shell nixpkgs#chromedriver` before running it; Chrome must also be installed and available
via Flutter's `CHROME_EXECUTABLE` when it is not found automatically.

From the Flutter app directory, invoke the runner with a driver, defines file, optional
comma-separated sizes (an empty string selects all), and one or more test targets:

```sh
zsh <tooling>/ws_runner/bin/route_walk_web.sh <driver.dart> <defines.json> <sizes> <target.dart> [target.dart ...]
```

It starts and stops ChromeDriver and runs each target in headless Chrome with WebAssembly.

## Live route-walk backend

The frontend's `LIVE=1` recipes use `ws_runner/bin/walk_backend.dart` to start a unique
disposable Compose project, discover its loopback gateway, pass `WALK_BACKEND_URL` to the
child command, and run `docker compose down -v` on exit. Supplying that URL skips the wrapper;
the caller owns cleanup. Resets destroy backend data, so never share an instance between runs or
use a real backend. For the scoped deterministic and random recipes, Android `adb reverse`,
Linux-to-macOS/Windows SSH tunnel, prerequisites and recovery after a forced kill, see the
frontend's `docs/guides/testing.md` (Live backend walks). Offline fault walks are separate.

## Quality stats report

`ws_runner/ws.sh --root <flutter-workspace> stats` (on Windows, `ws_runner/ws.ps1`)
reads saved results and prints the path to `build/quality-stats/index.html`. It never
runs a test, connects to a device, or updates a baseline. From the saved coverage and
critical-operation list it computes CRAP, branch coverage and benchmark coverage against the
current sources, and writes `build/quality-stats/quality-evidence.json`, which
`ws quality --evidence` accepts. Open the page directly in a
browser. Hosts can add a `just stats` alias and arrange for their existing collectors
to write these inputs:

| Input, relative to the host root | Source |
| --- | --- |
| `coverage/lcov.info` | Merged workspace line and branch coverage (e.g. `ws test` with `COVERAGE=1`) |
| The file `critical_operations:` names in `tooling.yaml` | Hand-maintained `critical` and `benchmarks` evidence ([Quality reference](#quality-reference)); a record may list the measured bench names in `baseline` |
| `build/quality-stats/coverage-app/lcov.info` | Optional app-only coverage; add `index.html` in the same directory for the annotated `genhtml` drill-down |
| `build/quality-stats/bench.json` | `agentctl bench` JSON, optionally with `revision` and `captured_at` |
| `build/quality-stats/ui/<device>/<scenario>.json` | `dart run ws_runner/bin/bench_ui.dart --input … --baseline … --report … --revision …`, reusing the UI comparator |
| `build/route-walk/run-*/` | `ws_runner/bin/record_route_walk.dart`: run metadata and native Flutter JSON test events or web case results |
| `build/random-walk/run-*/` | Existing `random_walk.dart` metadata and trace; the report shows the seed, attempts, and last failed action type, not the raw log or action arguments |

Inputs can come from different runs or commits; inspect each capture's metadata.
The route-walk section shows the newest 20 captures of each kind without deleting older
artifacts. Filtered walks and Android smoke sets are not full-suite runs. A random seed
repeats choices, not asynchronous timing.
Coverage percentage is calculated over the executable lines present in LCOV, not
all source files. Missing captures don't fail the command; invalid captures are
reported and give a nonzero exit. Compare performance only on the same environment
and prefer an idle runner or a dedicated test device. To share the page as a private
CI artifact, publish the HTML alongside the optional `coverage-app/` drill-down.
Inspect artifacts first: they can contain source code, paths, and device metadata.

## Quality reference

Run the quality command from tooling against a host checkout with `ws_runner/ws.sh --root <host> quality`.
Paths are relative to the host root (or absolute), and must stay inside it. With no scope, it checks
handwritten Dart sources under `lib/`. Tests are not targets. Build outputs, hidden directories,
and generated sources are excluded. A directory scope recursively selects its handwritten `lib/` Dart sources.
A scope that selects none exits 2, except an excluded directory such as `test`.
Cross-file rules may inspect the whole workspace, but findings remain limited to selected targets.
Package imports use the `name` from each package's `pubspec.yaml` when available, so a package
can live in a differently named directory.

```sh
ws_runner/ws.sh --root ../frontend quality
ws_runner/ws.sh --root ../frontend quality --file packages/core
ws_runner/ws.sh --root ../frontend quality --file packages/core/lib
ws_runner/ws.sh --root ../frontend quality --file packages/core/lib/src/model.dart
ws_runner/ws.sh --root ../frontend quality --file packages/core/lib/a.dart --file packages/core/lib/b.dart
ws_runner/ws.sh --root ../frontend quality --rules cyclomatic-complexity,parameter-count
ws_runner/ws.sh --root ../frontend quality --evidence quality.json --require-evidence
ws_runner/ws.sh --root ../frontend quality --fatal-warnings
```

`--rules` accepts comma-separated rule IDs; omit it to run all rules. `--list` prints IDs.
`--evidence <json>` supplies external evidence. Findings return 1 for hard rules, or any finding
with `--fatal-warnings`; `--require-evidence` also returns 1 for missing evidence. Invalid paths,
JSON, or rule IDs return 2. Without fatal flags, review-level findings and missing evidence are
reported but do not fail the command.

A file silences one rule with a directive on its own line, before the first declaration (imports and `part` lines may come first), for example
`// quality-ignore: parameter-count — the callers share one fixed signature`. It covers the whole
file for that rule, one directive per rule. The reason needs at least three words saying why the
code is right as it is; placeholders (TODO, FIXME, TBD) and reasons citing the plan or step that
produced them are rejected, as are unknown rule ids, malformed or duplicate directives, and
trailing directives, and directives after the first declaration. Each of these is a hard `quality-ignore` finding and silences nothing. A
valid directive whose rule ran and found nothing in its file is a hard `quality-ignore` finding
too (`silences nothing`), except for the evidence rules, which may not have run. An ignore in a
library file also silences cohesion, weighted-methods and dependency-fan-out findings in its
parts. Silenced findings are counted in a final `<n> finding(s) ignored` line and never fail the run.
The `smriti/quality-ignore` lint rule checks the directive text in every Dart file.

Evidence object keys and paths below use host-root-relative source paths. Counts/line numbers are
integers; branch hit arrays list each branch's execution count. The four external evidence rules:

```json
{
  "branches": { "frontend/lib/a.dart": { "12": [3, 0] } },
  "changedLines": { "frontend/lib/a.dart": [12] },
  "mutations": {
    "frontend/lib/a.dart": {
      "killed": 8,
      "survived": 2,
      "equivalent": 0,
      "invalid": 0
    }
  },
  "lines": { "frontend/lib/a.dart": { "12": 3 } },
  "critical": {
    "frontend/lib/a.dart": [{ "name": "parse", "line": 12, "scales": true }]
  },
  "benchmarks": {
    "frontend/lib/a.dart": [
      {
        "operation": "parse",
        "name": "parse-large",
        "sizes": [10, 100],
        "deterministic": true,
        "isolatedSetup": true,
        "verified": true
      }
    ]
  }
}
```

`branch-coverage` needs `branches` (line-string keys to nonnegative hit-count arrays) and requires
90% coverage; when `changedLines` is supplied, it evaluates only listed lines and skips files absent
from that map. `mutation-score` needs `mutations` per target file and requires at least 80% of
`killed / (killed + survived)`; `equivalent` and `invalid` are optional. `crap` needs `lines` per
target with line-string keys and hit counts; CRAP over 30 is reported. `benchmark-coverage` needs
`critical` entries (`name`, `line`, `scales`) and benchmark records with `operation`, `name`, nonnegative integer
`sizes`, and true `deterministic`, `isolatedSetup`, and `verified`; each operation needs one valid
named benchmark, with at least two distinct sizes when `scales` is true. A `critical` path that is not
a scanned source, such as a renamed file, is reported as missing evidence. `changedLines` maps paths
to lists of positive line numbers; files outside the scanned sources (tests, deletions) are ignored. Duplication flags a file when more than 3% of its distinct changed
lines have both their first and last tokens in matches of at least 20 normalized tokens.
The standard 80-token scan runs even if
`changedLines` is absent or invalid. Invalid evidence is
reported as missing/unavailable; `--require-evidence` makes that fatal.

### Which check owns a finding?

Run analysis, workspace lint, and quality together. `quality` does not run the other two.

| Owner | Responsibility |
| --- | --- |
| Dart analyzer | Unreachable statements (`dead_code`), unused private declarations, imports, and locals. |
| `ws lint` | Architecture and source conventions, including domain and IO imports, raw clocks in `apps/*/lib` and `packages/*/lib`, function length, and duplicate tests. |
| `ws quality` | Public declaration reachability, production clones, complexity, dependency structure, and ambient dependencies. `hidden-dependencies` checks `DateTime.now()` and `DateTime.timestamp()` only outside `smriti/clock` paths. |
| CI and evidence producers | Run tests, mutation checks, and benchmarks. Quality evaluates the supplied evidence against its thresholds. |

`quality --rules dead-code` uses Dart analyzer bindings and fails with exit 1 when it finds a
public function, class, method, or accessor unreachable from its workspace roots. Run the host's
`pub get` and generate its Dart sources first. Even with `--file`, it resolves the visible
workspace, including generated code and callers outside `lib/`. Only selected handwritten
`lib/` files receive findings. Roots include `main`, explicit exports and their public members,
entry-point annotations, and callers outside `lib/`. Private declarations are followed but are
not reported by this rule.

Every branch of a conditional import or export counts as reachable, limited to the names its `show`
and `hide` let through, so unused public declarations there are not reported.

Analyzer errors, conditional branches whose file is missing, and direct imports of
`dart:mirrors` make this scan exit 2 rather than claim it completed; findings of the other selected
rules are still printed. Dynamic calls conservatively
keep possible targets, and the rule cannot see consumers outside the checkout. A passing scan
means no unreachable declarations were found within this model, not that every declaration
executes at runtime or that every finding can be deleted in isolation.

## The agent workflow on this repo

Features here run through the same workflow as the frontend's: `tooling.yaml` makes this repo an
agentctl host and `scripts/just/workflow.just` carries the recipes (chains run on Linux only). Agents may change
`agentctl/` only; everything else is a human step. Start from the main checkout, on `dev`:

```zsh
just feature-start TOPIC=<topic> ISSUE=<n>   # worktree ../tooling-wk-<topic>, self hosting on
# fill in docs/specs/<topic>/requirements.md there, run claude, /agentctl:plan-feature <topic>
just publish-plan TOPIC=<topic>
just chain TOPIC=<topic> N=01
```

A run executes agentctl from the merge-base with `origin/dev`, never the worktree's
(`docs/workflow/workflow_self_hosting.md`).

On NixOS run it all inside this repo's `shell.nix`: `nix-shell`, or `direnv allow` once. It brings
Dart, `just` and the sandbox tools; Claude Code is your own install. Nothing goes in the system profile.

### Files shared with the host repos

This repo owns what the hosts share; a host holds a relative symlink (`../tooling/…` from its root),
never a copy. The frontend links `scripts/just/` (the workflow recipes and their argument parsers),
`docs/_templates/spec_*.md` and `.claude/agents/explorer.md`. Moving or renaming one of them breaks
the frontend's link, so change both repos together, and keep their text free of one repo's details.

## Develop

```zsh
just deps      # dart pub get
just lint      # lint-code and quality together
just lint-code # Lint workflow: analyze --fatal-infos and check formatting
just quality   # Quality workflow: ws quality --fatal-warnings on this repo
just test      # ws_runner then agentctl; PKG=agentctl just test for one (agentctl's suite is slow)
just format
just codegen   # build_runner in agentctl
```

Tests are self-contained: none needs the frontend checked out.
