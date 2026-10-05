---
tags:
  - spec
  - orchestrator-v4
topic: orchestrator_v4
area: brittleness
priority: P0
depends_on: []
---
# 09. Gates stop failing correct work, and a human can overrule one

Read `README.md` in this folder first, then the "Per step" table in
`docs/workflow/workflow_chain_run.md`.

## What

Five fixes to scope and pattern checks that halted chains on correct work, plus a recorded
one-shot override so a wrong gate no longer needs `agentctl` patched mid-chain.

## Why

13 of 34 halts were a gate or the orchestrator misreading correct work, and 4 more were the
scope check tripping on files no agent meant to change. `agentctl` was patched mid-chain at
least six times to get moving.

| Halt | Cause |
| --- | --- |
| PR #197, #234: "changes outside feature_deck: M tool/agentctl/…" | `check` diffs from the step's base, so a **human's** fix commit to `tool/` or `docs/` counts as the step's change |
| PR #197, #213: `outside_packages` lists `.bashrc`, `.claude/*`, `.gitmodules` | an agent's self-check runs inside its sandbox, which shows placeholder files that are not on disk (finding 7) |
| PR #213, and again in settings_shell 04: `forbid:` `Colors\.\w+` matched a frozen test file | `forbid:` is applied to every added line, tests included |
| PR #215: five `configure_dependencies.module.dart` files; PR #214: `docs/bases/costs.base` | generated or tool-touched files outside the step halt the commit |
| PR #215 twice, #217: goldens not written | the package had no `dart_test.yaml` golden tag, and the test-writer's hook forbids writing one |

## How it works

### 1. `check` judges only what the step's agents did

In `check` (`orchestrator_gates.dart`), build the changed-path list for `outside_packages` and
`outside_files` from a new `StepContext.agentChanges()`:

- paths changed by commits carrying this step's `Agent-Step` whose `Agent-Phase` is not
  `human`, plus
- uncommitted tracked changes, plus
- untracked files **under `packages/` or `apps/`** only.

Then drop every path under `protectedPaths` (`agent_settings.dart`; move the constant to a
file both layers can import). Agents cannot write those, so a change there is a human's.

Untracked files elsewhere are the sandbox's placeholders. On the real disk they do not exist,
and `Repo.commit` (which runs outside the sandbox) still halts on a real stray file.

### 2. `forbid:` applies to `lib/` by default

- `Git.addedLines(base, dirs:)` gets a path filter. `check` matches `forbid:` only against
  added lines of files under `<pkg>/lib/`.
- New optional step field `forbid_tests:` for patterns that must also hold in `test/`.
- `stepIssues` (`plan_check.dart`): every `forbid` and `forbid_tests` entry must compile as a
  `RegExp`.
- `docs/guides/planning.md` and `.claude/skills/plan-feature/SKILL.md`: document both.

### 3. Out-of-scope generated drift is reverted, not fatal

In `Repo.commit`, before the `outside` check, partition out-of-scope changes:

- **Revertable:** tracked files where `isGenerated(path)` is true, anything under
  `docs/bases/` or `docs/.obsidian/`, and anything under a `coverage/` directory.
  `git checkout -- <paths>`, log one line per file, append
  `{kind: 'reverted', paths}` to the ledger.
- **Everything else:** halt as today.

An untracked out-of-scope generated file is not revertable (deleting files is not this
function's job): it still halts.

### 4. Golden prerequisites are checked at red

- `red` (`commands/red.dart`): when the step has `goldens:`, each package must have a
  `dart_test.yaml` that declares the `golden` tag. Missing: problem
  `"<pkg>/dart_test.yaml does not declare the golden tag"`, key `golden_setup` in the verdict.
- `pre_edit.sh`: in the red phase the test-writer may also write `packages/*/dart_test.yaml`
  and `apps/*/dart_test.yaml`.
- `prompts/test-writer.md`, under `goldens:`: add the line that the package needs the tag.

### 5. Halt reports carry what the agents said

`climb`'s final halt and the dispute halts include the last agent's `summary` and `notes`
(they are in `AgentOutcome.structured`) under "What the last agent reported". Agents named the
gate bug in plain words in most of the halts above; the report showed only the gate JSON.
Keep the last outcome in `_attempt` and pass it to `Halt.details`.

### 6. One-shot gate override **(P)**

For the case where the gate is wrong and the work is right.

- `just chain TOPIC=<t> N=<NN> OVERRIDE=<key> REASON="<text>"` passes
  `--override=<key> --reason=<text>`.
- Allowed only when a halt record for exactly that key exists (the halt file of spec 08, or,
  without spec 08, the last `halt` ledger record), and never for `chain-gate`, `snap`, or a
  protected-path, secret or scope halt.
- Effect: the next time `ChainRun` would run that unit's gate, it records
  `{kind: 'override', key, reason}` in the ledger, treats the gate as passed, and the phase
  commit carries the trailer `Agent-Override: <reason>`. Add `Override` to `trailerKeys`.
- The chain PR body gets an "Overrides" section listing key and reason; the label
  `agent:overridden` is added.
- An override is consumed by one gate run. It never persists to another unit.

## Tests

- `check_gate_test.dart`:
  - a human-phase commit touching `tool/x` and `docs/y` inside the step's range: `check` passes;
  - an untracked `.bashrc` at the root: not in `outside_packages`; an untracked
    `packages/other/lib/x.dart`: is;
  - a `forbid` pattern matching only a test file passes; the same pattern in `forbid_tests`
    fails; a pattern matching a `lib/` line fails.
- `plan_format2_test.dart`: an invalid regex in `forbid` is a plan issue.
- `workflow_git_test.dart`: a commit whose pending changes include a modified tracked
  `packages/other/lib/di/x.module.dart` out of scope: the file is restored, the commit
  succeeds, the ledger has `reverted`; a modified out-of-scope hand-written file still halts.
- Red gate test: `goldens:` with no `dart_test.yaml` reports `golden_setup`.
- `run_chain_test.dart`:
  - a ladder exhaustion halt's details contain the fake agent's `notes`;
  - `override` without a matching halt is a `GateError`; with one, the gate fake is not called
    for that unit, the commit has `Agent-Override`, and the next unit's gate runs normally;
  - `--override=chain-gate` is rejected.

## Acceptance

- Replaying the five halts in the table as fixture cases, none halts (the golden one fails
  red with a fixable message instead).
- `just plan-check` on the existing `general_settings` spec still passes.

## Do

- Keep `Repo.commit`'s scope check as the last line of defence; only its handling of the
  listed revertable classes changes.
- List every override prominently in the PR: it is the reviewer's cue to look harder.
- Update `workflow_chain_run.md` (check row), `workflow_resumability.md` (halt row) and
  `docs/guides/planning.md` ("Halts, resuming, rolling back").

## Don't

- Don't widen "revertable" to hand-written files, `pubspec.yaml`, or anything untracked.
- Don't let an override skip a commit-scope, golden-outside-snap, protected-path or secret
  check: it replaces one gate verdict, nothing else.
- Don't apply `forbid:` to generated files.
- Don't make the override reusable or implicit; it needs the key and a reason every time.
