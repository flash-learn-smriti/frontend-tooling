---
title: Resumability
aliases:
  - resumability
  - rollback
  - halt
  - override
  - trailers
tags:
  - workflow
status: current
related:
  - "[[agentic_workflow]]"
  - "[[workflow_chain_run]]"
  - "[[workflow_phases]]"
  - "[[workflow_ladder]]"
  - "[[workflow_disputes]]"
  - "[[feature_runbook]]"
  - "[[workflow_decisions#W30: Rollback after merge opens a revert PR|W30]]"
---
# Resumability

Requirement 5 of the [[agentic_workflow]]: a run can be cut off at any point and re-running the same command continues from where it stopped. This note owns the trailers, re-runs, halts, overrides and rollback; what a human types after a halt is in the [[feature_runbook]].

## Git is the source of truth

Every phase boundary is a commit pushed to the chain branch with trailers:

```
Agent-Topic: paginate_browse_page
Agent-Chain: 01
Agent-Step: 01-03
Agent-Phase: <phase>
Agent-Attempt: 2
Agent-Rung: 3
```

Some commits add more, so the state can be rebuilt from them too:

```
Agent-Review: quality
Agent-Finding: F2
Agent-Override: <reason>
```

`Agent-Review` and `Agent-Finding` name the stage and finding on a review commit ([[workflow_review]]); `Agent-Override` carries the reason of an overridden gate verdict (below). The `Agent-Phase` values are in [[workflow_phases]].

The orchestrator rebuilds state from `git log` trailers alone. That works offline and survives losing the machine, because the branch is on GitHub. The **ledger** (`~/.local/state/agentctl/<topic>/chain-NN.jsonl`, outside the worktree so no agent can edit it) holds only costs and session ids for the current machine; its totals are mirrored to the chain PR at every step end. Before launching an agent, the orchestrator writes a *phase-in-progress* record there (`current.json`: role, rung, a `--session-id` it generated, and when the session last showed life) and a `{kind: launch}` ledger record, so a run that is killed still counts. A new chain starts with an empty `Agent-Phase: start` commit, because GitHub won't open a PR without one.

```mermaid
flowchart LR
    subgraph github["GitHub (survives the machine)"]
        commits["commits + trailers<br/><i>what is done</i>"]
    end
    subgraph local["this machine only"]
        ledger["ledger JSONL<br/><i>costs, session ids,<br/>phase-in-progress</i>"]
    end
    run(["just chain"]) --> rebuild["rebuild state"]
    commits --> rebuild
    ledger -. "if present" .-> rebuild
    rebuild --> next["first unfinished phase"]
```

Every state file under `<state>/<topic>/` is machine-local convenience and safe to delete. They are written atomically (a temp file, then a rename), and a reader that finds one damaged renames it to `<file>.corrupt-<time>`, logs a line and goes on as if it were missing: a lost review state means that review runs again, a ledger line that does not decode is skipped. A quarantined file is never deleted for you ([[workflow_decisions#W64: State files are atomic; a halt is remembered; only a warm session is resumed|W64]]).

## What re-running does

```mermaid
flowchart TD
    start(["just chain TOPIC=… N=NN"]) --> q{"what did preflight find?"}
    q -->|"dirty tree +<br/>in-progress record"| resume["claude -p --resume session-id<br/>same role, same rung: continue"]
    q -->|"dirty tree,<br/>no record"| stop1["stop: commit with<br/>Agent-Phase: human, or discard"]
    q -->|"clean tree, transcript gone"| rerun["rebuild from trailers,<br/>rerun the phase from its last commit"]
    q -->|"halt label present"| human["rerun the phase's gate<br/>after your Agent-Phase: human commit"]
    q -->|"usage limit hit"| sleep["sleep until reset + margin,<br/>fresh session from the brief"]
    q -->|"a lower chain or feat-topic moved"| restack{"restack conflict?"}
    restack -- yes --> stop2["halt before anything runs"]
    restack -- no --> rebuild["continue from trailers"]
```

| Interruption | What re-running `just chain` does |
| --- | --- |
| Ctrl-C or crash **mid-agent** (dirty tree, in-progress record exists) | Within `resume_within_minutes` of the session's last sign of life: `claude -p --resume <session-id>` with the same role and rung, "you were interrupted; continue". The agent's partial work and context are kept. Later the prompt cache is cold and a resume would pay for the whole conversation again ([[workflow_decisions#W52: Hard per-run token budgets; retries start fresh|W52]]), so a **fresh** session starts at the same rung and attempt, told that an earlier one was stopped, with the brief and the work so far. |
| A run **killed mid-agent** | Its tokens are counted anyway: at the start of the next run every `launch` ledger record with no `agent` record and a transcript gets an `agent` record of subtype `interrupted` carrying the usage the transcript shows. They count against the phase and chain budgets, never as an overrun. |
| Machine lost (transcript gone) | Clone or fetch, rebuild state from trailers, rerun the interrupted phase from its last commit. At most one phase is lost. |
| `kill -TERM` or Ctrl-C of the **orchestrator** | The orchestrator stops the agent's or gate's whole process group (no `claude` or `bwrap` left behind), writes `{kind: interrupted, key}` to the ledger, leaves `current.json` and exits 130. Re-running resumes like a crash. |
| **Hang**: an agent silent for `agent_idle_minutes` or running past `agent_max_minutes`, a gate past its limit | The watchdog (keys in [[workflow_ladder#Budgets]]) kills the process group and writes `{kind: watchdog, key, limit}`. An agent restarts in a **fresh** session (a hung session resumed hangs again) told that the earlier one was stopped, twice at most, then the gate decides as after any failed attempt. A gate runs once more; a second timeout halts with "the gate timed out twice". |
| **Usage limit** (Max plan) | The orchestrator detects the limit error, **sleeps until the reset time** plus a small margin, then starts a fresh session from the same brief, told that the earlier one's work is in the worktree: the prompt cache is gone by then, so resuming would pay for the whole conversation again ([[workflow_decisions#W52: Hard per-run token budgets; retries start fresh|W52]]). No halt. |
| **Network or GitHub down** | `gh`, `git fetch`, `git push` and `flutter pub get` that fail like an outage (`transientText`: no route, reset, 5xx, rate limit) are retried at 5 s, 15 s, 45 s, then every 2 min, up to `infra_retry_minutes`, and a retried create never duplicates (a PR is found by its head branch, an issue by its title, a comment or review by a hidden marker). A GitHub write that is only for show (PR body and labels, checklist, board card, feature PR list) gets two tries and is never fatal: it sets `<state>/needs-sync` and the next run starts by recomputing all of it (`syncGitHub`). Past the budget, or on any unexpected exception (its stack goes to `<state>/crash-<time>.log`), the run writes the halt report, labels the PR `agent:halted`, keeps `current.json` and exits **3**: nothing to fix, re-run unchanged. `just chain` and `just feature-run` re-run once after a 3. |
| Halt (the ladder failed, the gate failed the same way `stuck_after` times, a dispute past `disputes_per_step`, budget exceeded, `check` failed) | Label `agent:halted` and a PR comment with the halt report, which quotes what the last agent said. The in-progress record is cleared. Fix it by hand, commit with trailers `Agent-Topic`, `Agent-Chain`, `Agent-Step: CC-SS` and `Agent-Phase: human`, and rerun. The orchestrator re-runs that phase's gate and continues. A restack conflict stops preflight before anything runs. Any other error mid-run (a `GateError`, `git` failing) is a halt of this kind too; before the PR exists it is only printed. |
| **A gate that is wrong** | `just OVERRIDE=<CC-SS>/<red\|green\|polish\|check> REASON="<text>" chain TOPIC=<topic> N=<NN>` (`--override=<unit> --reason=<text>`) replaces that unit's next gate verdict once. Allowed only when the halt record names exactly that unit and marks it overridable: a spent ladder, a stuck phase (`stuck_after`, [[workflow_ladder#Same failure]]), two non-arbitrated disputes in a row or an arbitrated gate dispute past `disputes_per_step` ([[workflow_disputes]]), and a red or check spec-defect halt ([[workflow_amendment#Refusal]]). Never the chain gate, a snap, or a protected-path, secret or scope halt. It skips the unchanged-halt stop and tolerates the tree the halt left. The ledger gets `{kind: override, key, reason}`, the phase commit `Agent-Override: <reason>`, the chain PR an "Overrides" section and the label `agent:overridden`. Spent by one gate run, kept by nothing else; a second need means a second command ([[workflow_decisions#W65: Gates judge the agents' work; a human may overrule one verdict once\|W65]]). |
| **Re-run of a halt with nothing changed** | The halt is remembered in `<state>/<topic>/halt-NN.json`: the head, a hash of the uncommitted tree (contents included) and a hash of the step file (or the chain directory). A re-run that finds all three as the halt left them prints the stored report and `nothing changed since this halt; fix it, or re-run with RETRY=1`, and exits 1 before any network call or token. Anything differing deletes the memory and runs normally. `RETRY=1 just chain …` (`--retry`) runs on regardless; if the halt had spent the whole ladder, that unit re-runs its gate, then makes **one** attempt at the last rung (no new diagnosis), because the lower rungs already failed on this exact tree. Infrastructure halts are never remembered. |
| Dirty tree with **no** in-progress record | Your uncommitted edits. Preflight stops and tells you to commit them with an `Agent-Phase: human` trailer or discard them. |
| Step file edited between runs | Ignored for finished steps. Unfinished steps read the file fresh. |
| `feat-<topic>` or a lower chain moved | Restack: merge it into the chain branch (a started chain waits for the next restack or chain boundary); a conflict halts. Nothing is rebased or force-pushed. |

## Is it alive?

`just status TOPIC=<topic>` reads `<state>/<topic>/status.json`: pid, chain, key, role, model, the state (`agent`, `gate`, `github`, or `sleeping` with the time it ends) and the age of the last event, which the agent's stream refreshes every 30 s. It prints `DEAD` and exits 1 when the pid is gone while the state says work; `halted`, `finished` and `interrupted` are end states and never DEAD.

One run at a time: `run-chain` takes `<state>/<topic>/run.lock` and the machine-wide `<state>/agentctl/machine.lock` with an OS file lock ([[workflow_decisions#W62: A watchdog kills hangs; one run per topic and machine|W62]]); `restack`, `rollback` and `feature-finish` take the topic lock. A second run fails at once with "another chain run holds <path> (pid n)". The OS frees the lock when its process dies, so there is nothing stale to remove.

## Rollback

`just rollback TOPIC=<topic> STEP=<CC-SS>`

```mermaid
flowchart TD
    rb(["just rollback STEP=CC-SS"]) --> m{"chain PR merged?"}
    m -- no --> reset["reset the chain branch to the parent of the step's first commit<br/>force-push with lease, chain branch only"]
    m -- yes --> revert["build a revert of the step's commits<br/>from the retained chain branch<br/>open it as a PR into feat-topic"]
```

- **Before the chain is merged:** it resets the chain branch to the parent of that step's first commit and force-pushes (with lease) the chain branch only.
- **After the merge** ([[workflow_decisions#W30: Rollback after merge opens a revert PR|W30]]): it builds a revert of that step's commits from the retained chain branch and opens it as a PR into `feat-<topic>`.

## In the code

- `phases` and `trailerKeys` in `workspace/domain/trailers.dart` define the trailer block; `parseTrailers` rebuilds state from `git log`.
- `HaltRecord` and its memory in `chain/domain/halt_memory.dart` (`overridable`, `exhausted`); `GateOverride` in `chain/domain/gate_override.dart` checks an override against the halt.
- `Preflight` in `chain/presentation/run/preflight.dart` decides what a re-run does; `config.yaml` keys `resume_within_minutes`, `infra_retry_minutes` and `stuck_after`.
- `agentctl status` reads `status.json`; `rollback` is its own command.

## Why

- Git is the record and the ledger only a convenience, so a lost machine costs at most one phase ([[workflow_decisions#W64: State files are atomic; a halt is remembered; only a warm session is resumed|W64]]).
- A cold session is not resumed because the cache is gone ([[workflow_decisions#W52: Hard per-run token budgets; retries start fresh|W52]]); one run per topic and machine ([[workflow_decisions#W62: A watchdog kills hangs; one run per topic and machine|W62]]).
- A gate can be wrong, so one verdict can be overruled once ([[workflow_decisions#W65: Gates judge the agents' work; a human may overrule one verdict once|W65]]); a merged chain is undone by a revert PR ([[workflow_decisions#W30: Rollback after merge opens a revert PR|W30]]).
