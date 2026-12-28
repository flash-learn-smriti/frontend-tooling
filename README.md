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
| `docs/` | the workflow docs, see `docs/README.md` |

## How the frontend consumes it

In `smriti-mono` this repo is the `tooling/` submodule, next to `frontend/`; the frontend finds it
at `../tooling`, or at `TOOLING_DIR` when set. CI clones this repo's `main`. The frontend calls
`<tooling>/ws_runner/ws.sh` and `dart run <tooling>/agentctl/bin/agentctl.dart` through its `just`
recipes, and registers the marketplace from `../tooling/claude-marketplace`.

## Quality reference

Run the quality command from tooling against a host checkout with `ws_runner/ws.sh --root <host> quality`.
Paths are relative to the host root (or absolute), and must stay inside it. With no scope, it checks
handwritten Dart sources under `lib/`; `test/`, build outputs, hidden directories, and generated
sources are excluded. A directory scope recursively selects its handwritten `lib/` Dart sources.
Cross-file rules may inspect the whole workspace, but findings remain limited to selected targets.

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
`critical` entries (`name`, `line`, `scales`) and benchmark records with `operation`, `name`, integer
`sizes`, and true `deterministic`, `isolatedSetup`, and `verified`; each operation needs one valid
named benchmark, with at least two distinct sizes when `scales` is true. `changedLines` also enables duplication checks for matching blocks with over 3% changed lines; it is a
path-to-positive-line-list map (the standard 80-token duplication scan still runs). Invalid evidence is
reported as missing/unavailable; `--require-evidence` makes that fatal.

Quality rules that infer properties from source are heuristic checks, not proofs; review their
findings in context.

## Develop

```zsh
just deps      # dart pub get
just lint      # analyze --fatal-infos plus a format check
just test      # ws_runner then agentctl; PKG=agentctl just test for one (agentctl's suite is slow)
just format
just codegen   # build_runner in agentctl
```

Tests are self-contained: none needs the frontend checked out.
