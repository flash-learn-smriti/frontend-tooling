---
tags:
  - spec
  - orchestrator-v4
topic: orchestrator_v4
area: brittleness
priority: P0
depends_on: []
---
# 01. Remove the old workflow and format-1 plans

Read `README.md` in this folder first.

## What

Delete two things that are no longer used:

1. The old in-session `/run-chain` workflow: its Workflow script, its agents, its hooks and its
   `agentctl` commands.
2. Format-1 plans: goals, the goal gate, `workspace_red_ok`, and the commit-tag fallbacks that
   predate trailers.

After this, a plan is format 2 or `plan-check` rejects it.

## Why

- The last feature on the old workflow (issue #142) is closed. `docs/workflow/agentic_workflow.md`
  ("Migration") says to retire these pieces afterwards.
- Goal gates took 197 of 785 active minutes (25 %) in the measured chains and their fixers
  4.46M tokens. Format 2 already drops them (W55); keeping the code means every later change
  must be made and tested twice.
- Two code paths for finding a red commit (trailer, then tag) and two for running a chain
  (goals or no goals) are places for the next gate bug to hide.

## How it works after the change

- `Plan.load` reads `format:`. `planIssues` reports `plan.md: format 1 plans are retired; set
  format: 2` for anything else, so `run-chain` preflight stops with that message.
- A chain is a flat list of steps. `ChainRun.run` loops steps, then chain gate, bench, reviews,
  wrap-up.
- The red commit of a step is found by trailers only.

## Implementation

### Part A: old workflow

Delete, after confirming with `grep -rn` that nothing else references each one:

- `.claude/workflows/run-chain.js`
- `.claude/agents/runner.md`, `step-checker.md`, `reviewer.md`, and each of `arbiter.md`,
  `fixer.md`, `implementer.md`, `lint-fixer.md`, `skeptic.md`, `test-writer.md` **only if** the
  sole references are from `run-chain.js`. Keep `plan-critic.md` (`/plan-feature` uses it).
- `tool/agentctl/hooks/guard_paths.sh`, `deny_git_writes.sh`, `runner_only_agentctl.sh`
- `tool/agentctl/lib/src/commands/preflight.dart`, `commit.dart`, `chain.dart`, `coverage.dart`
  and their `case` branches and usage lines in `lib/agentctl.dart`.
  - `repo.dart` imports `trailer` from `commit.dart`: move that constant into `trailers.dart`.
  - `diff_coverage.dart` imports `hasCode` from `coverage.dart`: move it into
    `diff_coverage.dart`.
- `"Workflow(run-chain)"` in `.claude/settings.json`.
- The `planning_v1` note and every link to it (`docs/home.md`, `docs/guides/planning.md`,
  `docs/workflow/agentic_workflow.md`), and the "Migration" section of `agentic_workflow.md`.
- Tests that only cover the deleted commands.

### Part B: format 1

- `lib/src/spec.dart`: remove `Step.goal`, `Step.workspaceRedOk`, `Chain.goalOf`, `Chain.goals`,
  `Plan.redTag`, `Plan.implTag`, `Plan.reviewTag`. Keep `Plan.format`.
- `lib/src/commands/plan_check.dart`: remove `goalIssues`; add the "format 1 is retired" issue;
  the size rules (`sizeIssues`) now apply to every plan.
- `lib/src/step_context.dart`: `redCommit` uses `findTrailerCommit` only. Remove
  `Git.findCommit` if nothing else calls it.
- `lib/src/commands/polish.dart`: `polishVerify` always runs every test of the step's packages
  and always analyzes `directDependents`.
- `lib/src/commands/orchestrator_gates.dart` and `lib/agentctl.dart`: remove the `goal` gate
  command. `workspaceGate` stays for `chain-gate`.
- `lib/src/orchestrator/run_chain.dart`: remove `runGoal`, the goal branch of `nextUnit`, and
  the `goal` parameters threaded through `runStep`, `phaseRed`, `phaseGreen`, `redFix`,
  `phasePolish`, `phaseSnap`, `phaseCheck` and `trailersFor`. Briefs stop saying "goal $goal".
- `lib/src/orchestrator/pr_body.dart` and `templates/chain-pr.md`: remove the goals checklist;
  keep the step checklist.
- `lib/src/orchestrator/trailers.dart`: keep `Goal` in `trailerKeys` and `goal` in `phases` so
  old history parses. Nothing writes them any more.
- `.claude/skills/plan-feature/SKILL.md`, `.claude/agents/plan-critic.md`,
  `docs/guides/planning.md`, `docs/workflow/workflow_chain_run.md`,
  `docs/workflow/workflow_terminology.md`: remove goals and format 1.

## Tests

- `plan_format2_test.dart`: a plan with no `format:` or `format: 1` fails `planCheck` with the
  retirement message.
- `run_chain_test.dart`: delete goal-gate cases; the fixture plan becomes format 2; a full fake
  run produces no `Agent-Phase: goal` commit.
- `orchestrator_units_test.dart`: `parseLog` still parses a commit carrying `Agent-Goal: G1`
  and `Agent-Phase: goal`.

## Acceptance

- `grep -rn "run-chain.js\|runGoal\|workspace_red_ok\|redTag" tool .claude docs/guides docs/workflow`
  returns nothing.
- `dart run tool/agentctl/bin/agentctl.dart --help` lists no `preflight`, `commit`, `chain`,
  `coverage` or `goal` command.
- `just agentctl-test`, `just lint`, `just docs-check` are clean.

## Do

- Delete in two commits (Part A, Part B) so each is reviewable.
- Leave the old specs under `docs/specs/` untouched: they are history.
- Mark W26 and W7 in `workflow_decisions.md` as superseded by the new decision.

## Don't

- Don't delete `plan-critic.md`, `block_generated_edits.sh` or anything under
  `.claude/skills/`.
- Don't remove `Goal` from the trailer parser.
- Don't "migrate" old format-1 plans to format 2.
