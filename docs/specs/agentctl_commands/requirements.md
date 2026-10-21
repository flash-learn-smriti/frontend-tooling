---
tags:
  - spec
topic: agentctl_commands
status: In progress
created: 2026-10-20
issue: "[#262](https://github.com/Shakleen/smriti-frontend/issues/262)"
estimate_steps: 30
estimate_days: 3
self_hosting: true
planned_steps: 55
planned_days: 6
actual_days: 0.8
steps_per_day_actual: 68.8
---
# Agentctl commands

| | |
| --- | --- |
| **Status** | In progress |
| **Created** | 2026-10-20 |
| **Last updated** | 2026-10-21 |
| **Owner** | Shakleen Ishfar |
| **App version** | 0.5.9+0 |
| **Target version** | _TBD_ |
| **GitHub issue** | [#262](https://github.com/Shakleen/smriti-frontend/issues/262) |
| **Milestone** | [Orchestrator v5: maintainable agentctl](https://github.com/Shakleen/smriti-frontend/milestone/3) |
| **Branch** | `feat-agentctl_commands` |
| **PR** | _none yet_ |
| **Plan** | `plan.md` in this folder — written by `/plan-feature agentctl_commands` |

## Progress

<!-- Maintained by `just progress TOPIC=agentctl_commands` and the chain wrap-up, which also set the `status`
     property. Don't edit by hand. -->
<!-- progress:start -->
| Chain | What | Status | Steps | Updated |
| --- | --- | --- | --- | --- |
| 01 | Pins and seams | Done | 6 | — |
| 02 | Gate split | Done | 5 | — |
| 03 | Briefs split | Done | 5 | — |
| 04 | Plan check split | Done | 6 | — |
| 05 | Entry split | Done | 6 | — |
| 06 | Feature split | Done | 6 | — |
| 07 | Cli runner | Done | 7 | — |
| 08 | Commands | Done | 7 | — |
| 09 | Gate call | Ready for review | 7 | 2026-10-21 |
<!-- progress:end -->

## Overview

<!-- The problem, who has it, and why now. Two or three short paragraphs a teammate can read cold. -->

Moves the hand-rolled dispatch in `lib/agentctl.dart` onto `package:args`
`CommandRunner` in the presentation layer, one `Command` class per subcommand resolved
from the container, so a new command is a new file. Gate commands (red, green, polish,
check, quick, plan-check, docs-check, deps, …) share one gate interface and a freezed
result, and the chain's gate runner from the split calls them through it. Moves every
module the other features don't (spec, milestone, config, estimates, diff coverage,
flutter tests, gate cache, docs check, board, briefs, feature lifecycle, entry) into
its area's layers, splitting `github.dart`, `feature.dart`, `board.dart`, `entry.dart`,
`briefs.dart`, `plan_check.dart` and `orchestrator_gates.dart` by responsibility, and
deletes the 400-line allowlist: after this feature no `lib/` file is over the cap.
Steps are `tdd: refactor`. Command names, flags, JSON output and exit codes stay
exactly as they are, since `justfile` recipes and hooks call them. Pure refactor.


Settled while planning ([[specs/agentctl_commands/plan|plan]], D2): the brief was cut in two.
This feature does the commands, the gate contract and the six oversized files, and deletes
the allowlist. A new milestone feature, `agentctl_modules`, moves the other legacy modules and
removes the `GitHub`/`Board` typedefs, the raw `ws.git` calls, the `const` adapter defaults
and the `Platform.environment` reads. Gates keep running sandboxed: the chain's gate runner
asks for them through a typed [[specs/agentctl_commands/notes/gate_call|GateCall]], not an
in-process call (D6). Before chain 01, `dev` needs the
[[specs/agentctl_commands/notes/import_only_edits|import-only edits]] change to `check` (D3).

## Functional requirements

<!-- Numbered, one behaviour each. Say what the user can do, not how it is built. -->

1. Every agentctl subcommand is one class extending
   [[specs/agentctl_commands/notes/agentctl_command|AgentctlCommand]], in
   `lib/src/<area>/presentation/commands/<name>_command.dart`, registered with
   `@Injectable(as: AgentctlCommand)`; `lib/agentctl.dart` builds an `AgentctlRunner` from
   the container and has no `switch` over command names. Adding a command is a new file
   ([[specs/agentctl_commands/notes/commands|commands]]).
2. Every command that prints a verdict extends `GateCommand`, which writes the report file,
   prints the one JSON line and maps `ok` to the exit code for all of them.
3. [[specs/agentctl_commands/notes/gate_result|GateResult]] is freezed; its JSON is byte for
   byte today's.
4. The chain asks for each gate through a `GateCall` whose `toArgs()` is today's argv; the
   gate still runs as a subprocess inside the sandbox.
5. The CLI contract holds ([[specs/agentctl_commands/notes/cli_contract|CLI contract]]):
   command names, positionals, flags, JSON output and exit codes as today, with the
   deliberate changes D4 and D9.
6. `orchestrator_gates.dart`, `briefs.dart`, `plan_check.dart` and `feature.dart` are split
   into the `gates`, `plan`, `agents` and new `feature` areas and deleted; `entry.dart` keeps
   only the run-chain composition ([[specs/agentctl_commands/notes/split_map|split map]]).
7. No hand-written `lib/` file is over 400 lines, and `lineCapAllowlist` no longer exists.
8. Pure refactor otherwise: every existing test passes with its name and assertions.

## Acceptance examples

<!-- Given/When/Then for the behaviours you care most about. The planner derives the rest with
     you, and every step's tests trace back to one of these. Number them A1, A2, ... -->

- **A1** — Given the test case names and the assertion total of `tool/agentctl/test` at a
  step's base, when a `tdd: refactor` step ends, then every name still exists (file and group
  ignored) and the assertion total is not lower.
- **A2** — Given agentctl run in a git checkout, when it gets no arguments, then it prints the
  usage on stdout and exits 2; when it gets `--help`, then the usage names every one of the
  31 commands and it exits 0.
- **A3** — Given agentctl run in a git checkout, when it gets `nope`, `plan-check` (no topic),
  `quick t` (no `--since`), `status nosuch` (no run) or `plan-check nosuch` (no spec), then
  stdout is one JSON line with exactly the keys `gate`, `ok` (false) and `error`, the error's
  first line is `unknown command "nope"`, `plan-check: missing <topic>`,
  `quick: missing --since=<value>`, `no run has written a status yet: <path>` or
  `no such spec: docs/specs/nosuch`, and it exits 2.
- **A4** — Given a gate command, when it runs, then stdout is exactly one JSON line whose
  keys are `gate, ok, summary`, then `report` when one was written, then its data keys in
  order; it exits 0 when `ok` and 1 otherwise; and it writes
  `.agent/runs/<topic>/<report name>.json` (that map without `report`, plus `details`, two-space
  indent) only
  when `docs/specs/<topic>` exists (`motion-check` in an empty checkout: exit 0, no report;
  `plan-check demo` with an empty `docs/specs/demo/`: exit 1, report written).
- **A5** — Given a command, when it gets an unknown flag (`motion-check --bogus`), then it
  prints the JSON error `motion-check: Could not find an option named "--bogus".` (first
  line) and exits 2; when it gets `--since HEAD`, then it behaves as with `--since=HEAD`.
- **A6** — Given a `GateResult('g', ok: true, summary: 's', data: {'b': 1, 'a': 2})`, when
  `toJson(report: 'r')` runs, then the keys are `gate, ok, summary, report, b, a`; without
  `report` there is no `report` key; `details` never appears in `toJson`; `writeReport` writes
  `JsonEncoder.withIndent('  ')` of `{...toJson(report: null), 'details': details}` to
  `.agent/runs/<topic>/<name>.json` and returns that relative path; polish-verify's
  `failing_tests` and `dependent_errors` follow `diagnostics, boundary_violations` and
  `regressions`.
- **A7** — Given each `GateCall` of the gate call note, when `toArgs()` runs, then it equals
  today's argv (for example `GateCall.red('t', '01-02', fix: true)` →
  `['red', 't', '01-02', '--fix']`), and parsing it through the runner selects the command
  named by its first element with no usage error.
- **A8** — Given the chain-run tests with `FakeGates`, when a chain runs, then every argv
  sent to the sandbox is today's (the existing `calls` assertions), and no file in
  `lib/src/chain/presentation/` writes a gate argv as a list literal.
- **A9** — Given a container with an `AgentctlCommand` registered, when the runner gets its
  name, then that command runs and its exit code is returned; nothing but the new file and
  the generated container config changed.
- **A10** — Given a `config.yaml` at a path, when `ConfigFiles.at(path)` reads it, then
  budgets, ladder, board and `forbid_global` equal `ConfigRepository(path)`'s; a missing file
  gives the same defaults and unparsable YAML the same `Failure`.
- **A11** — Given the finished feature, when `test/structure_test.dart` runs, then no
  hand-written `lib/` file is over 400 lines, `lineCapAllowlist` does not exist,
  `commands/orchestrator_gates.dart`, `commands/plan_check.dart`, `orchestrator/briefs.dart`
  and `orchestrator/feature.dart` do not exist, `lib/agentctl.dart` has no `switch`, and the
  placement and import rules pass with the `feature` area.

## States

Not a UI change. The command line's own outcomes are the CLI contract's: exit 0, 1 (a failed
verdict, a dead run), 2 (usage or environment error), 3 (infrastructure stop), 75 (restart
from the trusted root), 130 (interrupt).

## Breakpoints

None: `tool/agentctl` is a command-line tool.

## Deletions and replaced behaviour

- The hand-rolled parse, the `switch`, `usage`, `_lockTopic` and `_int` in `lib/agentctl.dart`.
- `commands/orchestrator_gates.dart`, `commands/plan_check.dart`, `orchestrator/briefs.dart`,
  `orchestrator/feature.dart` — every symbol moves (split map); `planConfig` is deleted.
- `lineCapAllowlist`, the `allowlist:` parameter of `lineCapIssues` and the tests of both.
- The `ConfigRepository` fallback in `stepContext`; the `const` defaults D18 names.
- Unknown flags are no longer ignored; the usage text changes to the generated one (D4, D9).

## Non-functional requirements

<!-- Performance (120 fps), accessibility, offline, analytics. Coverage ≥ 90 % per chain is the default. -->

- ≥ 90 % line coverage on every new or changed lib file (per chain). The chain gate's diff
  coverage doesn't measure agentctl; moved lines keep the tests that covered them.
- Every new hand-written `lib/` file at or under 400 lines.
- Gate time: each step's `check` within `step_gate_minutes` (40).

## Out of scope

<!-- What this change explicitly does not do. -->

- `agentctl_modules` (D2): the other legacy modules, `config.dart`, `shell.dart`, `git.dart`,
  `claude.dart`, `board.dart`, `github.dart`, the `GitHub`/`Board` typedefs, the raw
  `ws.git` calls, the remaining `const` adapter defaults, `Platform.environment`,
  `legacyFolders`, moving `result.dart` and `entry.dart`'s composition.
- Running a gate in-process; freezing `GateOutcome`; the brief self-check strings.
- Unit tests per command (`agentctl_test_pyramid`).

## Wireframes

None.

## Open questions

- The `agentctl_modules` feature still has to be added to [[orchestrator_v5]] (on `dev`).
- `docs/workflow/agentic_workflow.md`'s file map names `briefs.dart` and
  `orchestrator_gates.dart`; agents can't edit `docs/`, so a human updates it after chain 06
  (or `agentctl_docs` does).

## Decisions

Settled during planning — see the **Decisions** table in `plan.md` beside this note.
