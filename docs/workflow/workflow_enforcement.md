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

**Gates and hooks run agent-written code** (tests, build hooks), so they run in a second sandbox: `tool/agentctl/sandbox/run.sh`, plain bubblewrap with no network, `/home`, `/mnt`, `/media`, `/srv`, `/run` and `/tmp` hidden, the worktree read-write except the protected paths and `.git` (read-only), its git dir read-only and a minimal environment. Gates run from an `agentctl` binary compiled per run into the state dir.

**The orchestrator never executes a script an agent could have written** ([[workflow_decisions#W58: The orchestrator runs only tooling from HEAD|W58]]). At start, `run-chain` checks that no protected path differs from `HEAD` (`Repo.protectedChanges`), then copies `run.sh` and the hooks *as committed at `HEAD`* (`git show`) into `<state dir>/tooling/`; gates, hooks and `post_edit.sh` run that copy. After every agent and every gate it checks the protected paths again and halts on any difference, never reverting it. The worktree's `.git` pointer is read once: a target inside the worktree is refused, and every orchestrator git call is pinned to the resolved git dir with `core.fsmonitor` and `core.hooksPath` switched off (`Workspace.git`).

**Self hosting changes where that tooling comes from.** For a feature with `self_hosting: true` in its committed requirements.md ([[planning#Self hosting]]), `tool/agentctl` is writable by its agents and `HEAD` is no longer trusted for it. The run executes the *trusted root* instead: a detached worktree at `git merge-base HEAD origin/dev` under the state dir, prepared by `tool/agentctl_trusted.sh` (protected, outside `tool/agentctl`), which compiles the orchestrator there and execs it with `AGENT_TRUSTED_ROOT`. The orchestrator, gate binary, `run.sh`, hooks, `prompts/`, `templates/` (so phase commit messages cannot forge `Agent-Phase: human`) and `config.yaml` (including `forbid_global`) all come from it; a root at an older merge-base makes the run exit 75 so the launcher moves it. Only `tool/agentctl` opens: the rest of `tool/` and `analysis_options.yaml` under it stay read-only and checked. Without the flag nothing changes.

Recipes that take `TOPIC` and run a chain (`chain`, `feature-run`, `restack`, `gh-sync`, `publish-plan`, `progress`, `status`, `rollback`) go through the launcher and re-run on exit 75 and 3. `feature-start`, `feature-finish` (which removes the trusted root), `plan-check` and `agentctl-test` run the worktree's own code on purpose.

## Trust boundaries

```mermaid
flowchart TD
    subgraph trusted["outside every sandbox: trusted"]
        orch["<b>orchestrator</b> (agentctl)<br/>git · gh · network · ledger · state dir"]
        tooling["state dir tooling/<br/>run.sh · hooks, from HEAD"]
        manifest["SDK manifest<br/>hashes of what flutter and dart run"]
        orch --> tooling
        orch --> manifest
    end
    subgraph agentbox["agent sandbox (Claude Code, dontAsk)"]
        agent["claude -p agent<br/>role settings file"]
        hooks["hooks<br/>pre_bash · pre_edit · pre_read · post_edit · session_start"]
        perms["permission rules<br/>Edit/Write worktree only"]
        agent --> hooks --> perms
    end
    subgraph gatebox["gate sandbox (bubblewrap, no network)"]
        gate["gates · tests · build hooks<br/>run agent-written code"]
    end
    wt[("worktree<br/>checkout's .env.dev and tls/")]
    prot[("protected paths and .git<br/>tool/ · docs/ · justfile · …")]
    sdk[("Flutter SDK and ~/.pub-cache<br/>shared with the developer's builds")]

    orch -->|"launches with per-role settings"| agentbox
    orch -->|"runs every gate through tooling/run.sh"| gatebox
    tooling -.->|"hooks"| hooks
    agentbox <--> wt
    gatebox <--> wt
    agentbox -->|"read only"| prot
    gatebox -->|"read only"| prot
    orch -->|"halts if one differs from HEAD"| prot
    agentbox -->|"read only, but bin/cache locks and stamps"| sdk
    gatebox -->|"SDK: throw-away overlay · pub cache: read only"| sdk
    orch -->|"verifies against the manifest, then runs"| sdk
```

An agent has no git write access, no `gh` and no network at all ([[workflow_decisions#W59: Agents have no network; the orchestrator resolves dependencies|W59]]). Dependencies and versions are the plan's ([[workflow_decisions#W75: The plan owns dependencies and versions|W75]]): a step's `deps:` and `version:` are applied by the **deps phase** before red (`pub add`/`pub remove` run by the orchestrator outside the sandbox, then `agentctl deps`, committed as `Agent-Phase: deps`), and in a human step by `agentctl step-deps` (`just step-deps`). The hooks deny every agent write to a `pubspec.yaml`, `pubspec_overrides.yaml` or `pubspec.lock` and its `pub get`/`add`/`remove`, with a message telling it to end with `test_dispute` naming a missing dependency; `check` halts, without a fixer, on a pubspec file in the agents' diff. The orchestrator's own pub get before a gate goes through the `pubspecProblems` check, and a pubspec naming a source agents may not add halts the chain.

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
    run --> post["PostToolUse post_edit<br/>analyze → errors and warnings"]
```

Headless means no human to ask, so "ask" becomes "block".

## Rules

| # | Rule | Mechanism |
| --- | --- | --- |
| 1 | No agent can touch anything outside its worktree (no deletes, no edits, no reads), nor anything the orchestrator runs | **Claude Code sandbox** for Bash: writes only to the worktree, the Dart caches and the lock and stamp files in the SDK's `bin/cache` (every other SDK entry and the pub cache are read-only, [[workflow_decisions#W60: Sandboxed code cannot change the Flutter SDK or the pub cache|W60]]); reads denied outside the worktree and its git dir; the workflow's own files (`protectedPaths`: `tool/`, `.claude/`, `docs/`, `justfile`, `analysis_options.yaml`, the root `pubspec.yaml`, …) and the `.git` pointer write-denied. **Permission rules** for the file tools: Edit and Write only inside the worktree, never the protected paths; Read outside it is denied by `dontAsk`. **No network** for agents (`allowedDomains` is empty); dependencies resolve through the deps phase and `agentctl deps` (above), which accepts only version constraints, `sdk:`, `workspace: true` and a `path:` that resolves inside `packages/` or `apps/`, and refuses a changed root pubspec, a new `dependency_overrides` section and any `pubspec_overrides.yaml`. **Hooks** as a second layer with reasons: `pre_bash.sh` blocks git writes, `gh`, `pub get`/`add`/`remove`/`upgrade`/`downgrade`, recursive `rm` of `/`, `~`, `.` or `*`, and prod/staging; `pre_edit.sh` guards paths per role and phase. **Gate sandbox** (above) for everything that executes agent-written code, with the same paths and the pub cache mounted read-only and the SDK behind a throw-away overlay. **SDK manifest:** before it runs the SDK outside a sandbox (`compileAgentctl`, every pub get), the orchestrator checks its executables against hashes recorded the first time it saw that Flutter version (`verifySdk`), and halts on a difference. **Trusted tooling** (above): hooks and `run.sh` run from a `HEAD` snapshot, and a protected path that differs from `HEAD` after any agent or gate halts the run. Headless means no human to ask, so "ask" becomes "block". |
| 2 | No agent reads secrets | **Only dev secrets exist in a worktree.** `feature-start` copies the main checkout's `.env.dev` and `apps/smriti/tls/` in ([[workflow_decisions#W51: Worktrees get the checkout's .env.dev and TLS certificate|W51]]); without a real `.env.dev` it writes a dummy from `.env.example` (invalid placeholders dropped so `env.dart`'s defaults apply, URLs, hosts and keys faked). agents may read `.env.dev` ([[workflow_decisions#W74: Agents may read .env.dev|W74]]), a `Read` deny rule covers `tls/`, `pre_edit.sh` blocks editing env files, and neither is ever staged. `env.g.dart` is baked from it, marked `skip-worktree` and never staged, so the worktree's bake can't be committed over the tracked one. Prod and staging env files never exist in a worktree; `Read` deny rules and sandbox read-denies cover them anyway, and `pre_bash.sh` blocks `ENV=prod` / `ENV=staging`. `just env-check` prints the ENV name and, per key, set or empty plus the length, never a value. **Nothing the orchestrator publishes carries a value** ([[workflow_decisions#W61: Nothing the orchestrator publishes may contain a dev secret|W61]]): `Repo.commit` halts, before staging, when the lines a commit adds or its message contain a secret value from `.env.dev`, a `tls/` private key or the orchestrator's credentials, naming the file and key only; every GitHub write that carries text is redacted to `[redacted:<name>]` and recorded in the ledger. It finds verbatim values only: an encoded or split secret gets through. |
| 3 | After every edit or write of a `.dart` file | `post_edit.sh` (PostToolUse) runs `dart analyze` on that file inside the gate sandbox and returns errors and warnings via `additionalContext`. It never rewrites the file, so the agent needn't re-read it; polish formats and fixes ([[workflow_decisions#W53: Agents start from a small context\|W53]]). It **warns** when a non-generated `lib/` file passes 500 lines. |
| 4 | Chain end: every test, every lint | The chain gate, run by the orchestrator. The first run of a chain tests every package; re-runs may skip a package whose inputs are unchanged since it passed ([[workflow_decisions#W71: The chain gate tests each package once and skips a package whose inputs did not change|W71]]). Per step, `polish --verify` analyzes the packages depending on the step's. |
| 5 | Read before edit | Native to Claude Code. No hook needed. |
| 6 | `find` / `cat` | **Allowed.** Rule dropped. |
| 7 | Coverage | **Diff coverage ≥ 90 %** of changed non-generated `lib/` lines, at the chain gate. |
| 8 | Role path guards | `pre_edit.sh`, phase-aware: the test-writer touches tests and `lib/` stubs in red, tests only in red-fix; the implementer never touches tests; the lint-fixer and fixer may, and their gates reject removed, renamed or weakened tests; only `packages/` and `apps/`, and only the step's packages during a step (`AGENT_PACKAGES`). |
| 9 | Keep working until the phase passes | **Fresh retries by the orchestrator** (a Stop hook can't do it, [[workflow_sandbox_findings]] finding 10): after an agent finishes, the orchestrator runs the phase's gate; if it fails, a fresh session gets the gate result, the tail of its report and the uncommitted diff, twice per rung, before escalating ([[workflow_decisions#W52: Hard per-run token budgets; retries start fresh\|W52]]). A resumed session re-sends its whole grown context on every turn; a fresh one starts from a ~15k-token brief. Every gate run lands in the ledger. The brief also gives each agent its gate command to run itself. |
| 10 | Context survives start, resume and compaction | Each agent starts from a **brief**: the step file, the Decisions and acceptance examples it cites, earlier gate failures, rulings and the role's lessons. It is the first prompt; `session_start.sh` re-injects it on `resume` and `compact` from the state dir. |
| 11 | Per-agent runaway guard | **Per-run budgets** (`budgets:` in `tool/agentctl/config.yaml`, [[workflow_decisions#W52: Hard per-run token budgets; retries start fresh\|W52]]): the orchestrator sums each API call's usage from the stream and kills a run past `run_tokens`; a phase stops at `phase_tokens`, and two overruns halt it as *step too big*, naming the budget that ran out; a human fix commit restarts the phase budget. `--max-turns` is the same on every rung. On top, a **token budget per chain**. The budget is unset for the first two chains, which are baselined; after that it's 10× the median, and exceeding it halts before the next agent launches, so the agent that crossed it still has its gate run and its work committed; a review saves its findings and each skeptic's verdict as they come. Agents run with auto-compaction on, so a long run summarizes its context rather than overflowing it. A **watchdog** ([[workflow_decisions#W62: A watchdog kills hangs; one run per topic and machine|W62]]) bounds time the same way: `agent_idle_minutes` (no stream line, default 15), `agent_max_minutes` (one launch, 45), `step_gate_minutes` (`red`, `green`, `snap`, `polish`, `check`, `quick`, `t`, 15) and `workspace_gate_minutes` (`chain-gate`, `bench`, 45) in the same `budgets:` block. It kills the whole process group and records `kind: watchdog` in the ledger; the usage-limit sleep is exempt. |
| 13 | Small context per turn | Every launch passes `--strict-mcp-config`; a session whose `init` lists an MCP tool halts the run. Writer roles run tests and codegen through `agentctl t` and `agentctl gen`, which print only failures; `pre_bash.sh` blocks raw `flutter test`, codegen, the workspace suite and reading `.agent/runs/` reports, naming the wrapper ([[workflow_decisions#W54: Agents run tests and codegen through compact wrappers\|W54]]). A file the brief holds in full and the role cannot edit (the step file, whole `read:` docs, linked notes, the implementer's frozen tests) is listed in `<state dir>/briefs/<session>.inlined`: `pre_read.sh` refuses a whole-file `Read` of it, and `pre_bash.sh` a `cat`, `head`, `tail` or `sed -n` of it for writer roles, both naming the file ([[workflow_decisions#W72: Agents are not sent back to files their brief already holds\|W72]]). `agentctl probe-context` measures the starting context. |
| 12 | Golden images and benchmark baselines are never agent-made | `pre_bash.sh` blocks `--update-goldens` and `--write-baseline`; `pre_edit.sh` blocks writing `test/goldens/**.png` and `benchmark/baseline.json`; **the orchestrator halts on any golden PNG changed outside the `snap` phase**, which also catches a forced update from test code (`forceUpdateGoldenFiles`); the `check` gate rejects PNGs no `goldens:` entry owns. Only `snap` (in the gate sandbox) or you (`just goldens`, `just bench-baseline`) write them. |
