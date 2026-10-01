---
title: Enforcement
aliases:
  - hooks permissions and sandbox
  - enforcement
tags:
  - workflow
  - sandbox
status: current
related:
  - "[[agentic_workflow]]"
  - "[[workflow_sandbox_findings]]"
---
# Enforcement: hooks, permissions and sandbox

How the [[agentic_workflow]] stops an agent doing what it shouldn't. Why each choice was made: [[workflow_sandbox_findings]].

Agents run as `claude -p --settings ~/.local/state/agentctl/<topic>/settings/<role>.json --setting-sources project --permission-mode dontAsk` with an explicit allowlist. The settings file is generated per role (`agentctl sandbox-settings <role>` prints it) and lives outside the worktree, so no agent can loosen the next one's sandbox. The orchestrator itself runs outside the sandbox and is the only process with git, `gh` and network access to GitHub.

**Gates and hooks run agent-written code** (tests, build hooks), so they run in a second sandbox: `tool/agentctl/sandbox/run.sh`, plain bubblewrap with no network, `$HOME`, `/run` and `/tmp` hidden, the worktree read-write, its git dir read-only and a minimal environment. Gates run from an `agentctl` binary compiled per run into the state dir.

## Trust boundaries

```mermaid
flowchart TD
    subgraph trusted["outside every sandbox: trusted"]
        orch["<b>orchestrator</b> (agentctl)<br/>git · gh · network · ledger · state dir"]
    end
    subgraph agentbox["agent sandbox (Claude Code, dontAsk)"]
        agent["claude -p agent<br/>role settings file"]
        hooks["hooks<br/>pre_bash · pre_edit · post_edit · session_start"]
        perms["permission rules<br/>Edit/Write worktree only"]
        agent --> hooks --> perms
    end
    subgraph gatebox["gate sandbox (bubblewrap, no network)"]
        gate["gates · tests · build hooks<br/>run agent-written code"]
    end
    wt[("worktree<br/>no secrets: dummy .env.dev")]

    orch -->|"launches with per-role settings"| agentbox
    orch -->|"runs every gate through run.sh"| gatebox
    agentbox <--> wt
    gatebox <--> wt
```

An agent has no git write access, no `gh`, and network access only to `pub.dev` and `storage.googleapis.com`.

## Layers for one agent action

```mermaid
flowchart LR
    act["agent action"] --> pre{"PreToolUse hook<br/>pre_bash / pre_edit<br/>role + phase aware"}
    pre -- blocked --> reason["denied with a reason"]
    pre -- allowed --> perm{"permission rules<br/>dontAsk allowlist"}
    perm -- denied --> reason
    perm -- allowed --> sb{"Claude Code sandbox<br/>fs + network limits"}
    sb -- denied --> reason
    sb -- allowed --> run["action runs"]
    run --> post["PostToolUse post_edit<br/>format · fix · analyze → diagnostics"]
```

Headless means no human to ask, so "ask" becomes "block".

## Rules

| # | Rule | Mechanism |
| --- | --- | --- |
| 1 | No agent can touch anything outside its worktree: no deletes, no edits, no reads | **Claude Code sandbox** for Bash: writes only to the worktree and the SDK and Dart caches; reads denied outside the worktree and its git dir; the workflow's own files (`tool/`, `.claude/`, `docs/`, `justfile`, `analysis_options.yaml`) write-denied. **Permission rules** for the file tools: Edit and Write only inside the worktree, never the protected paths; Read outside it is denied by `dontAsk`. **Hooks** as a second layer with reasons: `pre_bash.sh` blocks git writes, `gh`, recursive `rm` of `/`, `~`, `.` or `*`, and prod/staging; `pre_edit.sh` guards paths per role and phase. **Gate sandbox** (above) for everything that executes agent-written code. Headless means no human to ask, so "ask" becomes "block". |
| 2 | No agent reads secrets | **No secret exists in a worktree.** `feature-start` writes a dummy `.env.dev` generated from `.env.example`: invalid placeholders are dropped so `env.dart`'s defaults apply, and URLs, hosts and keys get fake values. `env.g.dart` is baked from it and marked `skip-worktree`, and it is never staged, so the dummy bake can't be committed over the tracked one. Prod and staging env files never exist in a worktree; `Read` deny rules and sandbox read-denies cover them anyway, and `pre_bash.sh` blocks `ENV=prod` / `ENV=staging`. `just env-check` prints the ENV name and, per key, set or empty plus the length, never a value. |
| 3 | After every edit or write of a `.dart` file | `post_edit.sh` (PostToolUse) runs `dart format`, `dart fix --apply` and `dart analyze` on that file inside the gate sandbox (about 2.5 s) and returns diagnostics via `additionalContext`. It **warns** when a non-generated `lib/` file passes 500 lines. |
| 4 | Goal and chain end: every test, every lint | Goal and chain gates, run by the orchestrator. |
| 5 | Read before edit | Native to Claude Code. No hook needed. |
| 6 | `find` / `cat` | **Allowed.** Rule dropped. |
| 7 | Coverage | **Diff coverage ≥ 90 %** of changed non-generated `lib/` lines, at goal and chain gates. |
| 8 | Role path guards | `pre_edit.sh`, phase-aware: the test-writer touches tests and `lib/` stubs in red, tests only in red-fix and pin; the implementer never touches tests; the lint-fixer and fixer may, and their gates reject removed, renamed or weakened tests; only `packages/` and `apps/`, and only the step's packages during a step (`AGENT_PACKAGES`). |
| 9 | Keep working until the phase passes | **Same-session retry by the orchestrator** (a Stop hook can't do it, [[workflow_sandbox_findings]] finding 10): after an agent finishes, the orchestrator runs the phase's gate; if it fails, it resumes the same session with the gate result, up to twice per rung, before escalating. Fixing inside the same context is far cheaper than a fresh agent (about 50k tokens of cold start), and every gate run lands in the ledger. The brief also gives each agent its gate command to run itself. |
| 10 | Context survives start, resume and compaction | Each agent starts from a **brief**: the step file, the Decisions and acceptance examples it cites, earlier gate failures, rulings and the role's lessons. It is the first prompt; `session_start.sh` re-injects it on `resume` and `compact` from the state dir. |
| 11 | Per-agent runaway guard | `--max-turns` per rung, plus a **token budget per chain**. The budget is unset for the first two chains, which are baselined; after that it's 10× the median, and exceeding it halts before the next agent launches, so the agent that crossed it still has its gate run and its work committed; a review saves its findings and each skeptic's verdict as they come. Agents run with auto-compaction on, so a long run summarizes its context rather than overflowing it. |
| 12 | Golden images and benchmark baselines are never agent-made | `pre_bash.sh` blocks `--update-goldens` and `--write-baseline`; `pre_edit.sh` blocks writing `test/goldens/**.png` and `benchmark/baseline.json`; **the orchestrator halts on any golden PNG changed outside the `snap` phase**, which also catches a forced update from test code (`forceUpdateGoldenFiles`); the `check` gate rejects PNGs no `goldens:` entry owns. Only `snap` (in the gate sandbox) or you (`just goldens`, `just bench-baseline`) write them. |
