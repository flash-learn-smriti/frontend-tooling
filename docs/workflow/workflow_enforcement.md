---
title: Enforcement
aliases:
  - hooks permissions and sandbox
  - enforcement
  - protected paths
tags:
  - workflow
status: current
related:
  - "[[agentic_workflow]]"
  - "[[workflow_dependencies]]"
  - "[[workflow_sandbox_findings]]"
  - "[[workflow_decisions]]"
---
# Enforcement: hooks, permissions and sandbox

How the [[agentic_workflow]] stops an agent doing what it shouldn't. Why each choice was made: [[workflow_sandbox_findings]].

Agents run as `claude -p --settings ~/.local/state/agentctl/<topic>/settings/<role>.json --setting-sources project --permission-mode dontAsk` with an explicit allowlist. The settings file is generated per role (`agentctl sandbox-settings <role>` prints it) and lives outside the worktree, so no agent can loosen the next one's sandbox. The orchestrator itself runs outside the sandbox and is the only process with git, `gh` and network access to GitHub.

**Gates and hooks run agent-written code** (tests, build hooks), so they run in a second sandbox: `tool/agentctl/sandbox/run.sh`, plain bubblewrap with no network, `/home`, `/mnt`, `/media`, `/srv`, `/run` and `/tmp` hidden, the worktree read-write except the protected paths and `.git` (read-only), its git dir read-only and a minimal environment. Gates run from an `agentctl` binary compiled per run into the state dir.

**The orchestrator never executes a script an agent could have written** ([[workflow_decisions#W58: The orchestrator runs only tooling from HEAD|W58]]). At start, `run-chain` checks that no protected path differs from `HEAD` (`Repo.protectedChanges`), then copies `run.sh` and the hooks *as committed at `HEAD`* (`git show`) into `<state dir>/tooling/`; gates, hooks and `post_edit.sh` run that copy. After every agent and every gate it checks the protected paths again and halts on any difference, never reverting it. The worktree's `.git` pointer is read once: a target inside the worktree is refused, and every orchestrator git call is pinned to the resolved git dir with `core.fsmonitor` and `core.hooksPath` switched off (`GitRepositoryInterface`).

Under `self_hosting: true` the tooling comes from a trusted root instead of `HEAD`, and `tool/agentctl` opens to its agents: [[workflow_self_hosting]].

## Trust boundaries

```mermaid
flowchart TD
    subgraph trusted["outside every sandbox: trusted"]
        orch["<b>orchestrator</b> (agentctl)<br/>git · gh · network · ledger · state dir"]
        tooling["state dir tooling/<br/>run.sh · hooks, from HEAD<br/>(the trusted root under self hosting)"]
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
    prot[("protected paths and .git")]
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

An agent has no git write access, no `gh` and no network at all ([[workflow_decisions#W59: Agents have no network; the orchestrator resolves dependencies|W59]]). Dependencies and versions are the plan's: [[workflow_dependencies]] says how the deps phase applies them and [[workflow_dependencies#The pubspec guard]] how agents are kept out of the pubspecs.

## Device tests

An integration file or a `-d linux` verify command needs an X display, which the gate sandbox has no host socket for. agentctl starts one itself, only around the run: Xvfb on the first free display from `:99`, torn down in a `finally`. The sandbox sets `XDG_RUNTIME_DIR` to `/run/user/<uid>`, and the display creates `/tmp/.X11-unix` (a fresh tmpfs a non-root Xvfb won't create) and pins Mesa's EGL vendor so an installed NVIDIA glvnd vendor can't crash it ([[workflow_sandbox_findings]] finding 31).

The agent sandbox can't run it: Xvfb starts there but no socket appears (`/tmp` is read-only, `socket(AF_UNIX)` is denied), so there `agentctl t` on an integration file fails with "device runs happen in the gates" and only the gates run device tests. A display that doesn't start within its wait is `display_unavailable` and halts ([[workflow_gates#red]]). Preflight seeds the native-asset cache and checks Xvfb and the SDK's `linux-x64` engine artifacts for a chain with an integration file (`mise run setup:system`, `flutter precache --linux`). The gates run each top-level `testWidgets` of an integration file in its own `flutter test --name '^<name>$'` process on its own display, so no case inherits another's statics, timers or plugin state; a file with fewer than two cases, a `group` or an interpolated case name runs whole. A step with an integration file gets `device_gate_minutes` per gate and `device_file_minutes` per device run (`budgets:`, [[workflow_ladder#Budgets]]). `pre_edit.sh` treats `*/integration_test/*` as test code, so the test-writer may write it in red and the implementer may not.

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
    run --> post["PostToolUse post_edit<br/>analyze → errors and warnings<br/>ws lint --file → custom rules"]
```

Headless means no human to ask, so "ask" becomes "block".

## Protected paths

No agent writes these, and the gate sandbox mounts them read-only. The orchestrator halts when one differs from `HEAD` after any agent or gate.

- Every entry of `protectedPaths`: `tool`, `.claude`, `.github`, `docs`, `justfile`, `CLAUDE.md`, `AGENTS.md`, `melos.yaml`, `analysis_options.yaml` and the root `pubspec.yaml`.
- On top of those, the permission rules and `pre_edit.sh` deny every `**/analysis_options.yaml` and `docs/specs/*` (a wrong test or spec is a dispute, not an edit, [[workflow_disputes]]).
- Every pubspec, lock and overrides file: [[workflow_dependencies#The pubspec guard]].
- **Self hosting exception.** `tool/agentctl` is writable by its agents, except `tool/agentctl/analysis_options.yaml`: [[workflow_self_hosting#What opens]].

## Rules

| # | Rule | Mechanism |
| --- | --- | --- |
| 1 | No agent can touch anything outside its worktree (no deletes, no edits, no reads), nor anything the orchestrator runs | **Claude Code sandbox** for Bash: writes only to the worktree, the Dart caches and the lock and stamp files in the SDK's `bin/cache` (every other SDK entry and the pub cache are read-only, [[workflow_decisions#W60: Sandboxed code cannot change the Flutter SDK or the pub cache|W60]]); reads denied outside the worktree and its git dir; the [[#Protected paths]] and the `.git` pointer write-denied. **Permission rules** for the file tools: Edit and Write only inside the worktree, never the [[#Protected paths]]; Read outside it is denied by `dontAsk`. **No network** for agents (`allowedDomains` is empty); dependencies resolve through the deps phase and `agentctl deps` ([[workflow_dependencies#What agentctl deps accepts]]). **Hooks** as a second layer with reasons: `pre_bash.sh` blocks git writes, `gh`, `pub get`/`add`/`remove`/`upgrade`/`downgrade`, recursive `rm` of `/`, `~`, `.` or `*`, and prod/staging; `pre_edit.sh` guards paths per role and phase. **Gate sandbox** (above) for everything that executes agent-written code, with the same paths and the pub cache mounted read-only and the SDK behind a throw-away overlay. **SDK manifest:** before it runs the SDK outside a sandbox (`compileAgentctl`, every pub get), the orchestrator checks its executables against hashes recorded the first time it saw that Flutter version (`verifySdk`), and halts on a difference. **Trusted tooling** (above): hooks and `run.sh` run from a `HEAD` snapshot (the trusted root under self hosting, [[workflow_self_hosting#Trusted root]]), and a protected path that differs from `HEAD` after any agent or gate halts the run. Headless means no human to ask, so "ask" becomes "block". |
| 2 | No agent reads secrets | **Only dev secrets exist in a worktree.** `feature-start` copies the main checkout's `.env.dev` and `apps/smriti/tls/` in ([[workflow_decisions#W51: Worktrees get the checkout's .env.dev and TLS certificate|W51]]); without a real `.env.dev` it writes a dummy from `.env.example` (invalid placeholders dropped so `env.dart`'s defaults apply, URLs, hosts and keys faked). agents may read `.env.dev` ([[workflow_decisions#W74: Agents may read .env.dev|W74]]), a `Read` deny rule covers `tls/`, `pre_edit.sh` blocks editing env files, and neither is ever staged. `env.g.dart` is baked from it, marked `skip-worktree` and never staged, so the worktree's bake can't be committed over the tracked one. Prod and staging env files never exist in a worktree; `Read` deny rules and sandbox read-denies cover them anyway, and `pre_bash.sh` blocks `ENV=prod` / `ENV=staging`. `just env-check` prints the ENV name and, per key, set or empty plus the length, never a value. **Nothing the orchestrator publishes carries a value** ([[workflow_decisions#W61: Nothing the orchestrator publishes may contain a dev secret|W61]]): `Repo.commit` halts, before staging, when the lines a commit adds or its message contain a secret value from `.env.dev`, a `tls/` private key or the orchestrator's credentials, naming the file and key only; every GitHub write that carries text is redacted to `[redacted:<name>]` and recorded in the ledger. It finds verbatim values only: an encoded or split secret gets through. |
| 3 | After every edit or write of a `.dart` file | `post_edit.sh` (PostToolUse) runs `dart analyze` on that file inside the gate sandbox (under self hosting, also on `tool/agentctl/*` files) and returns errors and warnings via `additionalContext`, with an analysis cache in the state dir that only this hook binds, so a warm run takes well under a second. It never rewrites the file, so the agent needn't re-read it; polish formats and fixes ([[workflow_decisions#W53: Agents start from a small context\|W53]]). It **warns** when a non-generated `lib/` file passes 500 lines. It also runs the custom rules on the file (`ws lint --file`, [[code_style#Custom lint rules]]) in the sandbox and appends their violations; `.claude/hooks/lint_edited_file.sh` gives interactive sessions the same output and stays quiet when `AGENT_WT` is set. |
| 4 | Chain end: every test, every lint | [[workflow_gates#chain gate]]. Per step, `polish --verify` analyzes the packages depending on the step's ([[workflow_gates#polish]]). |
| 5 | Read before edit | Native to Claude Code. No hook needed. |
| 6 | `find` / `cat` | **Allowed.** Rule dropped. |
| 7 | Coverage | [[workflow_gates#chain gate]]. |
| 8 | Role path guards | `pre_edit.sh`, phase-aware, enforces each role's writes ([[workflow_roles_and_models]]; the implementer edits tests only under [[workflow_tdd_modes#refactor|tdd: refactor]]); only `packages/` and `apps/` (and `tool/agentctl` under self hosting), and only the step's packages during a step (`AGENT_PACKAGES`). |
| 9 | Keep working until the phase passes | **Fresh retries by the orchestrator** (a Stop hook can't do it, [[workflow_sandbox_findings]] finding 10): after an agent finishes, the orchestrator runs the phase's gate and, if it fails, launches a fresh session with the result before escalating ([[workflow_ladder#Attempts]]). Every gate run lands in the ledger. The brief also gives each agent its gate command to run itself. |
| 10 | Context survives start, resume and compaction | Each agent starts from a **brief**: the step file, the Decisions and acceptance examples it cites, earlier gate failures, rulings and the role's lessons. It is the first prompt; `session_start.sh` re-injects it on `resume` and `compact` from the state dir. |
| 11 | Per-agent runaway guard | **Budgets** (`budgets:` in `tool/agentctl/config.yaml`): the orchestrator kills a run past its token limit, halts a phase or a chain that spends its own, and a **watchdog** kills a hang ([[workflow_ladder#Budgets]]). `--max-turns` is the same on every rung. Agents run with auto-compaction on, so a long run summarizes its context rather than overflowing it. |
| 13 | Small context per turn | Every launch passes `--strict-mcp-config`; a session whose `init` lists an MCP tool halts the run. Writer roles run tests and codegen through `agentctl t` and `dart run tool/agentctl/bin/gen.dart <package>`, which print only failures; `pre_bash.sh` blocks raw `flutter test`, codegen, the workspace suite and reading `.agent/runs/` reports, naming the wrapper ([[workflow_decisions#W54: Agents run tests and codegen through compact wrappers\|W54]]). A file the brief holds in full and the role cannot edit (the step file, whole `read:` docs, linked notes, the implementer's frozen tests) is listed in `<state dir>/briefs/<session>.inlined`: `pre_read.sh` refuses a whole-file `Read` of it, and `pre_bash.sh` a `cat`, `head`, `tail` or `sed -n` of it for writer roles, both naming the file ([[workflow_decisions#W72: Agents are not sent back to files their brief already holds\|W72]]). `agentctl probe-context` measures the starting context. |
| 12 | Golden images and benchmark baselines are never agent-made | `pre_bash.sh` blocks `--update-goldens` and `--write-baseline`; `pre_edit.sh` blocks writing `test/goldens/**.png` and `benchmark/baseline.json`; **the orchestrator halts on any golden PNG changed outside the `snap` phase**, which also catches a forced update from test code (`forceUpdateGoldenFiles`); the `check` gate rejects PNGs no `goldens:` entry owns. Only `snap` (in the gate sandbox) or you (`just goldens`, `just bench-baseline`) write them. |

## In the code

- `protectedPaths` and `isProtectedPath(selfHosting:)` (`workspace/domain/protected_paths.dart`) are the list and its self hosting exception; `Repo.protectedChanges` is the check against `HEAD`.
- The extra denies are in `agent_settings.dart` and `hooks/pre_edit.sh`; `sandbox/run.sh` mounts the list read-only.

## Why

- A workflow that could rewrite its own tooling, plan or analyzer rules could pass its own gates, so the orchestrator runs only tooling from `HEAD` ([[workflow_decisions#W58: The orchestrator runs only tooling from HEAD|W58]]) and agents have no network ([[workflow_decisions#W59: Agents have no network; the orchestrator resolves dependencies|W59]]). Probe results: [[workflow_sandbox_findings]].
