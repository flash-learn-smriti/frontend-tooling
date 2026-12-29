---
title: Workflow decisions
tags:
  - workflow
status: current
related:
  - "[[agentic_workflow]]"
---
# Workflow decisions

Every decision behind the [[agentic_workflow]], W1 onward. Source: **U** = the user's answer in
the design session, **P** = proposed by the designer and not explicitly confirmed (audit these),
**verified** = settled by a probe. Link one as `[[workflow_decisions#W17: …|W17]]`, with the full
heading. Add one at the end with the next number; mark a replaced one `revised` or `superseded`
and say by what.

## W1: Resumability is the fifth requirement; one run is one chain

*U · accepted · 2026-09-28*

The fifth hard requirement is Resumability. One autonomous run = one task chain, started by hand.

## W2: Determinism means the process, not model output

*U · accepted · 2026-09-28*

Determinism means the process (phases, gates, hooks, constraints), not model output. Entry points are `just` recipes backed by `agentctl`.

## W3: Orchestrator is agentctl launching claude -p per role

*U · accepted · 2026-09-28*

Orchestrator is an external script launching `claude -p` per role, built by extending `agentctl` (Dart). No in-session UI.

## W4: Cost means tokens; Sonnet by default, no Haiku runner

*U · accepted · 2026-09-28*

Cost means tokens (Max plan). Mostly Sonnet, Opus for hard work and review, Haiku only for summaries. No Haiku runner.

## W5: Batch red/green per step, no waiting agents

*U · accepted · 2026-09-28*

Keep batch red/green per step. No one-test cycles, no waiting agents; every agent exits when done.

## W6: Commit and push at every phase boundary

*U · accepted · 2026-09-28*

Commit and push at every phase boundary with trailers. Steps are the rollback unit, via `just rollback`.

## W7: A goal is the workspace-green boundary

*U · superseded by [[workflow_decisions#W57: Format 1 and the old workflow are retired|W57]] · 2026-09-28*

A Goal is the workspace-green boundary: full `just test`, lint, format and diff coverage.
**Superseded by [[workflow_decisions#W57: Format 1 and the old workflow are retired|W57]]:** goals are gone and the chain gate is the only workspace-green boundary.

## W8: Every branch merges through a GitHub PR

*U · accepted · 2026-09-28*

Every branch merges via a GitHub PR. Chain PRs are squash-merged, and chain branches are kept until the feature merges into `dev`.

## W9: Merging the chain PR is acceptance

*U · accepted · 2026-09-28*

**You** merge chain PRs, and merging is acceptance. The next chain won't start until the previous chain PR is merged.

## W10: Resume the same session after any interruption

*U · revised · 2026-10-04*

Resume the same agent session after an interruption. **Revised by
[[workflow_decisions#W52: Hard per-run token budgets; retries start fresh|W52]]:** after a
usage-limit sleep the agent starts a fresh session from its brief and the work in the worktree;
the prompt cache is gone by then, so resuming re-pays the whole conversation. On the Max plan, sleep until the limit resets. Human fixes use an `Agent-Phase: human` commit. Edited step files are ignored for finished steps. Rebase onto a moved `feat`.

## W11: GitHub is the backbone; git trailers are the truth

*U + P · accepted · 2026-09-28*

GitHub is the backbone: feature issue, chain sub-issues with links to the spec and plan, draft PRs, inline findings, halt comments, labels. Git trailers are the source of truth.

## W12: /plan-feature runs in the worktree; publish-plan does GitHub

*U · accepted · 2026-09-28*

`/plan-feature` runs inside the worktree. `publish-plan` creates the issues and the draft PR. Rewriting `/plan-feature` is in scope for the build.

## W13: Five-rung escalation ladder per phase

*U · accepted · 2026-09-28*

Escalation ladder per phase: Sonnet low → Sonnet medium → Sonnet high → Opus medium → Opus high with reviewer notes. 5 attempts, then halt.
Amended by [[workflow_decisions#W68: The ladder is configured; a phase that fails the same way stops climbing|W68]]: the rungs are `ladder:` in `config.yaml`, each role has its own start and top rung, and a repeated identical failure ends the climb early.

## W14: Token budget per chain from a two-chain baseline

*U + P · accepted · 2026-09-28*

Token budget per chain: baseline from the first two chains, then 2× the median.

## W15: Deterministic checks replace the per-step LLM check

*U · accepted · 2026-09-28*

The per-step LLM check is replaced by deterministic checks (case names, package scope, `forbid:` patterns, test immutability).

## W16: Two-stage chain-end review with a skeptic

*U + P · revised by [[workflow_review#Stages|the chain review]] and [[workflow_roles_and_models#spec-reviewer|the spec-reviewer's model]] · 2026-09-28*

Chain-end review: stage 1 spec (Opus high), stage 2 quality (Sonnet high), a Sonnet skeptic per finding (since [[workflow_decisions#W69: One skeptic per reviewer run|W69]], per reviewer run). ~~Correctness fixes go through red/green; convention fixes are made directly.~~ Every confirmed finding is fixed by one `fixer` run, or deferred to the reviewer ([[workflow_decisions#W70: Review fixes are one fixer run each, and a finding it cannot fix is deferred|W70]]).

The part marked **P** (skeptic) was proposed by the designer and not explicitly confirmed.

## W17: Keep the arbiter; one dispute per step

*U + P · revised by [[workflow_disputes#Limits|disputes]] · 2026-09-28*

Keep the arbiter. One dispute per step. "Spec wrong" opens a `spec-defect` issue and halts.

The part marked **P** (limit) was proposed by the designer and not explicitly confirmed.

*The limit is revised by [[workflow_decisions#W66: The red gate rejects tests that pass or fail on their setup|W66]]: two disputes per step.*

## W18: Goldens replace PR screenshots

*U · revised · 2026-09-28*

~~Screenshots deferred until goldens exist.~~ **Revised:** goldens exist; the PR's image diff is the screenshot.

## W19: No MCP or LSP for agents

*U + P · revised · 2026-09-28*

~~Adopt the Dart/Flutter MCP plugin for roles that need it.~~ **Revised:** no MCP or LSP for agents, because MCP servers run outside the sandbox (finding 14). `dart-lsp` stays for interactive use.

The original decision was your answer; the revision was proposed after a finding while building and is not explicitly confirmed.

## W20: Sandbox on; no agent access outside its worktree

*U · accepted · 2026-09-28*

Sandbox on. No agent access outside its worktree, with specific holes for the SDK and caches.

## W21: Worktrees get a dummy .env.dev

*U · superseded by [[workflow_decisions#W51: Worktrees get the checkout's .env.dev and TLS certificate|W51]] · 2026-09-28*

Secrets: worktrees get a **dummy** `.env.dev` generated from `.env.example`, never the real one, so no secret exists there and `env.g.dart` needs no deny. Prod/staging env files are unreadable anyway. `just env-check` verifies without leaking. (Replaces "copy `.env.dev`" after the sandbox finding.)

## W22: Warn past 500 lines; 90 % diff coverage

*U + P · accepted · 2026-09-28*

Warn (not block) past 500 lines. `find` and `cat` allowed. Diff coverage ≥ 90 % at goal and chain gates.

The part marked **P** (threshold) was proposed by the designer and not explicitly confirmed.

## W23: The orchestrator keeps agents working by resuming

*U + P · revised · 2026-10-04*

Keep agents working until the phase passes, and restore context on resume/compaction. **Revised:** the keep-working loop is the orchestrator resuming the same session (a Stop hook is ignored with `--json-schema`, finding 10); the SessionStart hook re-injects the brief. **Revised again by [[workflow_decisions#W52: Hard per-run token budgets; retries start fresh|W52]]:** the loop runs fresh sessions, each told the last gate result and shown the work so far.

The original decision was your answer; the revision was proposed after a finding while building and is not explicitly confirmed.

## W24: Lessons log split by audience

*U · accepted · 2026-09-28*

Lessons log split by audience; each role reads only its own file. Amended by [[workflow_decisions#W67: A harness kit in the test-writer brief; scoped, capped lessons|W67]]: a brief carries only the newest few lessons whose tag it needs.

## W25: Branch, worktree and ignore naming

*U · accepted · 2026-09-28*

Branch names `feat-<topic>` and `feat-<topic>--NN`, worktree `frontend-wk-<topic>`, `*-wk-*` git-ignored in the mono repo.

## W26: Goals live in step frontmatter and a Goals table

*U · superseded by [[workflow_decisions#W57: Format 1 and the old workflow are retired|W57]] · 2026-10-04*

Goals are a `goal:` field in step frontmatter plus a Goals table. IDs stay `CC-SS`.
**Superseded by [[workflow_decisions#W55: Format-2 plans size every step in code and drop goals|W55]]**
for format-2 plans, then by [[workflow_decisions#W57: Format 1 and the old workflow are retired|W57]], which retires format 1 and its goals.

## W27: CI stays on main only

*U · accepted · 2026-09-28*

CI stays on `main` only for now.

## W28: Finish refactor_keyboard_shortcut on the old workflow

*U · accepted · 2026-09-28*

Finish `refactor_keyboard_shortcut` on the old workflow.

## W29: Agents never resolve merge conflicts

*P · accepted · 2026-09-28*

Agents never resolve merge conflicts; a rebase conflict halts.

## W30: Rollback after merge opens a revert PR

*P · accepted · 2026-09-28*

Rollback after merge opens a revert PR built from the retained chain branch.

## W31: Rung 5 gets an Opus diagnosis of rungs 1–4

*P · accepted · 2026-09-28*

Rung 5's "reviewer notes" come from a read-only Opus diagnosis of rungs 1–4.

## W32: Lessons files capped at about 40 entries

*P · accepted · 2026-09-28*

Lessons files are capped at about 40 entries, with a Haiku merge pass. Amended by [[workflow_decisions#W67: A harness kit in the test-writer brief; scoped, capped lessons|W67]]: the cap is now 24.

## W33: Unix-socket workaround only under AppArmor, with socket denies

*verified · accepted · 2026-09-28*

The sandbox runs with `allowAllUnixSockets` only where Ubuntu's AppArmor restriction needs it (its sysctl is 1, or a probe finds bubblewrap can't nest: finding 29), plus read-denies on every host socket path that exists (`/run/user/<uid>`, `/run/dbus`, X11, ICE, container engines, tmux, screen, `ssh-agent`). The Dart caches and the lock and stamp files in the SDK's `bin/cache` are writable; the rest of the SDK and the pub cache are read-only ([[workflow_decisions#W60: Sandboxed code cannot change the Flutter SDK or the pub cache|W60]]). Agents launch with the resolved SDK on `PATH` and `XDG_RUNTIME_DIR` unset.

## W34: Gates run in their own bubblewrap sandbox

*P · accepted · 2026-09-28*

Gates and hooks run agent-written code, so they run in their own bubblewrap sandbox (no network) from a compiled `agentctl`.

## W35: Orchestrator state lives outside the worktree

*P · accepted · 2026-09-28*

Ledger, in-progress record, per-role settings and briefs live in `~/.local/state/agentctl/<topic>/`, outside the worktree.

## W36: Two same-session retries per rung

*P · superseded · 2026-10-04*

Two same-session retries per rung before escalating. **Superseded by
[[workflow_decisions#W52: Hard per-run token budgets; retries start fresh|W52]]:** two fresh
attempts per rung.

## W37: feature-start formats after codegen and commits once

*P · accepted · 2026-09-28*

`feature-start` formats after codegen and commits whatever still differs, once.

## W38: The lint-fixer may edit tests without changing meaning

*P · accepted · 2026-09-28*

The lint-fixer may edit tests; `polish --verify` rejects any change in their meaning.

## W39: A check failure halts

*P · accepted · 2026-09-28*

A `check` failure halts (there is no agent in that phase).

## W40: The token budget counts every token

*P · accepted · 2026-09-28*

The token budget counts all tokens, cache reads included.

## W41: Worktrees get the native-asset cache copied in

*P · accepted · 2026-09-28*

Worktrees get the native-asset download cache copied from the main checkout.

## W42: Agents never run the workspace suite

*P · accepted · 2026-09-28*

Agents never run the workspace suite; a signal-killed gate is retried once; one chain at a time per machine.

## W43: Goldens with alchemist, platform and CI variants

*U · accepted · 2026-09-28*

Goldens with alchemist. Only CI goldens (text as blocks, every OS) are committed, in `<pkg>/test/goldens/ci/`; platform goldens are disabled because their real-text pixels differ between operating systems.

## W44: Only a human judges goldens

*U · accepted · 2026-09-28*

Goldens are rendered by the orchestrator's `snap` phase and judged only by you, through the PR image diff. No model looks at a PNG.

## W45: Golden scope: design widgets, then every page state

*U · accepted · 2026-09-28*

Scope: `design` widgets, then every page's loading, empty, error and loaded states at three breakpoints in light and dark. Each feature adds goldens for the pages it touches.

## W46: Steps declare goldens; snap halts on anything else

*P · accepted · 2026-09-28*

A step lists its goldens in `goldens:`; `snap` halts on an unstable or undeclared golden, and the orchestrator halts on any golden PNG changed outside `snap`.

## W47: Goldens get their own test config and fonts

*P · accepted · 2026-09-28*

Goldens live in `test/goldens/` with a nested `flutter_test_config.dart`, so the app fonts (read from `apps/smriti`'s assets, plus a Bengali fallback) load for goldens alone.

## W48: Count budgets gate; timings are report-only

*U · accepted · 2026-09-28*

Performance: count budgets gate (`QueryCounter`, `BuildCounter`, emitted states); timings via `benchmark()` are report-only in the chain PR, against a baseline only you refresh. Frame timing is deferred and never runs in CI.

## W49: benchmark() lives in test_support

*P · accepted · 2026-09-28*

`benchmark()` lives in `test_support` instead of adding `benchmark_harness`: median of 7 batches, one `BENCH` line `agentctl bench` parses. What is called out is in [[workflow_gates#bench]].

## W50: Docs live in an Obsidian vault at docs/

*U · accepted · 2026-09-29*

All prose (guides, the workflow design, decisions, lessons, sources and feature specs) lives in
the `docs/` Obsidian vault. The old top-level agent-doc and spec folders are retired; the archived
plans stay in git history. Package `AGENTS.md` and `README.md` files stay beside their code.

- Notes link with wikilinks and unique names; spec files are path-qualified. Places `agentctl`
  parses stay plain text.
- Core Bases, Templates, Canvas and mermaid; Excalidraw is the only community plugin, pinned and
  installed by `just docs-setup`.
- Every folder has one job, and `agentctl docs-check` (also run by goal and chain gates) enforces
  links, names, placement and frontmatter.

**Why:** backtick paths were not navigable and nothing checked them. A vault gives backlinks, a
graph and queryable frontmatter while staying plain markdown for agents. Research:
[[obsidian-vault-research]]. Conventions: [[documentation]].

## W51: Worktrees get the checkout's .env.dev and TLS certificate

*U · accepted, read rule amended by [[workflow_decisions#W74: Agents may read .env.dev|W74]]; the `.env.dev` half superseded by [[workflow_decisions#W79: Secrets come from secretspec and the OS keyring|W79]] · 2026-10-04*

`feature-start` copies the main checkout's real `packages/core/env/.env.dev` and
`apps/smriti/tls/` into the worktree, replacing whatever is there, so the worktree bakes and
serves what the developer's checkout does. Without a real `.env.dev` it falls back to the
[[workflow_decisions#W21: Worktrees get a dummy .env.dev|W21]] dummy. Agents still can't edit
env files (`pre_edit.sh`), a `Read` deny rule covers `tls/`, and `neverStaged` keeps both out
of every commit. Agents may read `.env.dev` ([[workflow_decisions#W74: Agents may read .env.dev|W74]]).

**Why:** the dummy bake pointed every URL at `example.invalid`, so a worktree couldn't run the
app against the dev backend or serve `run-web` over HTTPS.

## W52: Hard per-run token budgets; retries start fresh

*U + P · accepted · 2026-10-04*

`budgets:` in `tool/agentctl/config.yaml` caps every agent launch. The orchestrator counts each
API call's usage as the stream arrives and kills the run past `run_tokens` (`budget_exceeded`);
every launch of one unit of work (`01-03/green`) together stops at `phase_tokens`. `--max-turns`
is `max_turns` on every rung: a higher rung is a smarter model, not a longer leash. A failed gate
is retried by a **fresh** session (`attempts_per_rung` per rung) whose brief carries the gate's
result, the tail of its report and the uncommitted diff, never by resuming. Two runs over budget
in one phase, or a spent phase budget, halt as **step too big**: a bigger model doesn't shrink a
step; a re-plan does.

**Why:** ledger tokens are summed over calls, so a phase costs turns × context. Resumed sessions
and 80–150-turn rungs let single phases reach 2.5–3.3M tokens; nothing stopped them before the
chain-level budget, which was off. The goal (U) is a deterministic ceiling per step; the numbers
(P) are a first setting, tuned from the per-run context and call counts the ledger now records
and the wrap-up commits under `runs/assets/`.

## W53: Agents start from a small context

*P · accepted · 2026-10-04*

Every launch passes `--strict-mcp-config`, and a session whose `init` event lists an MCP tool
halts the run (`tool_leak`): [[workflow_decisions#W19: No MCP or LSP for agents|W19]] is now
enforced. `post_edit.sh` only analyzes the edited file (errors and warnings); it no longer
formats or fixes it, so agents don't re-read after every edit; polish formats and fixes.
`budgets.system_prompt: replace` swaps Claude Code's default system prompt for
`tool/agentctl/prompts/_base.md`; it stays `append` until a probe chain shows quality holds.

**Why:** a probe on 2026-10-04 found the claude.ai connectors loading into `claude -p`: the
second call's context was 38.5k tokens without `--strict-mcp-config` and 11.1k with it. That
floor is paid on every turn of every agent.

## W54: Agents run tests and codegen through compact wrappers

*P · accepted · 2026-10-04*

`agentctl t <test files>` runs test files and prints only the failures with the head of each
error; `agentctl gen <package>` runs `build_runner` and `gen-l10n` in one package and prints only
errors. `pre_bash.sh` blocks writer roles from raw `flutter test`, codegen, the workspace suite
and gate reports under `.agent/runs/`, naming the wrapper to use; a `Read` deny rule covers the
reports. Briefs inline the `read:` texts and, for the implementer, the step's tests.

**Why:** every line of output stays in the context and is re-sent on each later turn. Raw test
output, re-read gate reports and workspace-wide codegen (which rewrote other packages' DI files
and halted a chain) drove the expensive runs.

## W55: Format-2 plans size every step in code and drop goals

*U + P · accepted · 2026-10-04*

A plan whose `plan.md` frontmatter says `format: 2` is held by `plan-check` to: one package and
one test file of at most six cases per step; a `files:` list of at most three hand-written `lib/`
files, which the `check` gate enforces (`outside_files`); file-scoped `verify:` with no codegen;
at most six Do bullets nested one level, and a Don't section; `read:` sections (`path#Heading`)
for files over 8 KB; and an implementer brief within `budgets.brief_tokens`, measured with the
code that builds it. Format 2 has no goals and no steps allowed to leave the workspace red: each step's
`polish --verify` also analyzes the packages that depend on its own, and the chain gate is the
only workspace gate. A chain gate red only in tests gets one fixer per failing package before
the workspace-wide fixer. Format-1 plans ran as before until [[workflow_decisions#W57: Format 1 and the old workflow are retired|W57]] retired them.

**Why:** the size rule lived only in the plan critic's judgement, and the steps that cost the
most broke it most (several packages, 3–7 test files, 12–15 cases, briefs of 21–34k tokens).
Goals bounded how often the workspace suite ran, not any agent's tokens, and their fixer was one
of the largest unscoped units. The user allowed dropping goals if they didn't reliably cut
tokens (U); the replacement checks are proposed (P).

## W56: The quality review runs in batches

*P · accepted · 2026-10-04*

The chain's quality review is split into batches of at most 40k characters of diff, files
grouped by package and a package kept whole when it fits; each batch goes to its own reviewer
with the diff inlined. A chain diff is never handed over as a `--stat` to read file by file.

**Why:** every general_settings chain diff was over the 60k-character inline limit, so the
reviewer read it file by file; one review cost 2.64M tokens.

## W57: Format 1 and the old workflow are retired

*U · accepted · 2026-10-04*

A plan is format 2 or `plan-check` rejects it (`plan.md: format 1 plans are retired; set
format: 2`), so `run-chain` stops at preflight. A chain is a flat list of steps: no goals, no
goal gate, no step that may leave the workspace red; the chain gate is the only workspace gate,
and every step's `polish --verify` runs all its packages' tests and analyzes their direct
dependents. Every red
commit and every finished step or chain is found by `Agent-*` trailers alone; the commit tags
of the old workflow are no longer read. The in-session `/run-chain` Workflow script, its agents
(all but `plan-critic`), its hooks and the `preflight`, `commit`, `chain` and `coverage`
commands are deleted. `Agent-Goal` and `Agent-Phase: goal` still parse, so the history of
format-1 chains reads as before; nothing writes them. Supersedes
[[workflow_decisions#W7: A goal is the workspace-green boundary|W7]] and
[[workflow_decisions#W26: Goals live in step frontmatter and a Goals table|W26]].

**Why:** the last feature on the old workflow is closed. Goal gates took a quarter of the
measured chains' active time, and two ways to run a chain and to find a red commit meant every
later change had to be made and tested twice.

## W58: The orchestrator runs only tooling from HEAD

*U · revised by [[workflow_self_hosting#Trusted root|the trusted root]] · 2026-10-04*

Agent-written code is treated as hostile, so nothing it could write runs outside a sandbox.
The gate sandbox mounts `protectedPaths` and the worktree's `.git` read-only (only
`tool/agentctl/.dart_tool`, `build` and `coverage` are bound read-write again) and hides `/home`, `/mnt`,
`/media` and `/srv`. `run-chain` refuses a `.git` pointer into the worktree and pins every
orchestrator git call to the git dir it resolved, with `core.fsmonitor` and `core.hooksPath`
off. It refuses to start while a protected path differs from `HEAD`, then runs `run.sh` and the
hooks from a `git show HEAD:` copy in the state dir. After every agent and every gate a
protected path that differs from `HEAD` halts the run; it is never reverted. The root
`pubspec.yaml` joins `protectedPaths`. Wrap-up writes `docs/` only after its last agent ran.

**Why:** gates bound the whole worktree read-write, so a test could rewrite `run.sh`, a hook,
the `justfile` or the `.git` pointer, and the orchestrator would run the result unsandboxed
before the commit-scope check ever saw it.

## W59: Agents have no network; the orchestrator resolves dependencies

*U · accepted · 2026-10-04*

The agent sandbox allows no network host. Saving a package `pubspec.yaml` runs `post_edit.sh`,
which calls the orchestrator's `agentctl deps` directly, outside the sandbox: it checks every
pubspec under `packages/` and `apps/` that differs from `HEAD` (`pubspecProblems`), and only
when nothing is refused runs `flutter pub get`, then marks the resolution current and seeds
the native-asset cache. Allowed: version constraints, `sdk: flutter|dart`, `workspace: true`
and a `path:` that resolves, symlinks followed, inside `packages/` or `apps/`. Refused: `git:`,
`hosted:`, any other path, a changed root pubspec, a new `dependency_overrides` section, any
`pubspec_overrides.yaml` and an unparsable pubspec. The orchestrator runs the same check
before every gate and resolves through `deps`, so a refused source halts the chain instead of
being fetched. `pre_bash.sh` blocks `pub get`, `add`, `upgrade` and `downgrade`; agents run
with `FLUTTER_SUPPRESS_ANALYTICS` and `DO_NOT_TRACK`.

**Why:** `storage.googleapis.com` is a general object store, so any file an agent could read
(the real `.env.dev` since W51) could be uploaded; and the orchestrator's unsandboxed pub get
would clone any `git:` URL an agent wrote. pub get is the only thing that runs outside a
sandbox on agent input. Accepted residual risk: pub still asks pub.dev for the package names a
pubspec lists, a few bytes per request; closing that needs an offline mirror.

## W60: Sandboxed code cannot change the Flutter SDK or the pub cache

*U · accepted · 2026-10-04*

The gate sandbox mounts the SDK with `--overlay-src` and `--tmp-overlay`, so its writes die with
the sandbox, and binds `~/.pub-cache` read-only; `~/.dartServer`, `~/.dart-tool` and
`~/.config/flutter` are empty tmpfs mounts. The one persistent analyzer cache is
`post_edit.sh`'s (`<state dir>/analysis-cache`, bound read-write only when that hook asks):
the hook runs nothing but `dart analyze`, so agent code never writes it, and a gate never reads it. It needs bubblewrap 0.11 or newer: preflight runs
`flutter --version` inside it and stops when that fails, with no fallback to a writable bind.
In the agent sandbox the pub cache is readable only. The SDK stays in `allowWrite`, because a
write hole under a read-allowed parent is read-only (findings 3 and 28), and every SDK entry
but `bin/` and `bin/cache/` is write-denied, as are the executables in `bin/cache`, the
`flutter_web_sdk`, `flutter.version.json` and the SDK's `.git`: only the lock and stamp files
`flutter` rewrites on every call stay writable (finding 27). On top, `verifySdk` hashes what
the orchestrator runs unsandboxed (`bin/flutter`, `bin/dart`, `bin/internal/`, the Dart VM,
its snapshots and `flutter_tools.snapshot`), records the hashes per Flutter version in the
state dir the first time (`feature-start`, `run-chain`), and checks them in `run-chain` before
the gate sandbox and `compileAgentctl` and before every pub get of a chain; a difference stops
the run and tells the operator to reinstall the SDK.

**Why:** both sandboxes could write the whole SDK and the pub cache, which the orchestrator and
the developer's own builds run outside any sandbox: a test that rewrote `bin/flutter` ran with
the developer's full access at the next pub get, and a source edited in the pub cache never
shows in a PR. Accepted residual risk: a new file can still be created at the SDK root or in
`bin/cache` (nothing runs one); a stamp an agent rewrites can make the next unsandboxed call
download official engine artifacts again, which the manifest then reports; and
`resolveFlutterSdk` runs `flutter --version` once before the manifest is checked.


## W61: Nothing the orchestrator publishes may contain a dev secret

*U · accepted, value source revised by [[workflow_decisions#W79: Secrets come from secretspec and the OS keyring|W79]] · 2026-10-04*

`SecretSet` (`secrets.dart`) collects the secret values a worktree holds: the values of
`.env.dev` keys named like `KEY|SECRET|TOKEN|PASSWORD|PASS|DSN|PRIVATE|CREDENTIAL` that are at
least 12 characters and differ from `.env.example`'s, the base64 body lines of the private keys
in `apps/smriti/tls/`, and the `ANTHROPIC_*` and `CLAUDE_*` credentials of the orchestrator's own
environment. `Repo.commit` scans the lines a commit adds (the whole file when it is new or
binary) and its message, and **halts** on a hit before anything is staged: the report names the
file and the key, never the value. A `RedactingGitHub` wrapped around `GhCli` in
`runChainCommand` **redacts** every write that carries text (PR, issue and milestone titles and
bodies, comments, reviews) to `[redacted:<name>]` and appends a `redacted` ledger record with the
names. The set is loaded once per run and reloaded when `.env.dev` changes.

**Why:** since [[workflow_decisions#W51: Worktrees get the checkout's .env.dev and TLS certificate|W51]]
the real `.env.dev` is readable in a worktree (`cat` works where the `Read` deny rule does not),
and with the network closed ([[workflow_decisions#W59: Agents have no network; the orchestrator resolves dependencies|W59]])
the orchestrator is the one channel left: it commits and pushes what agents write and posts their
text to GitHub. A commit halts instead of being redacted because the agent wrote the value into
source on purpose or by a serious mistake. Accepted residual risk: only verbatim values are
found; an encoded or split secret passes. Other env values (URLs, flags) are not scanned for, as
they would halt ordinary work.


## W62: A watchdog kills hangs; one run per topic and machine

*P · accepted · 2026-10-04*

Nothing used to bound time: `IoShell` waited on `Process.run` and `ClaudeCli` read the agent's stream
until it closed, so a hung `flutter test` or agent held a chain for hours under the label
`agent:running`. Now `Shell.runWithEnv` takes a `timeout`; an `IoShell` that has one starts the child
under `setsid` (one process group), and `killGroup` sends the group TERM, then KILL after 5 s. A timed
out call answers exit 124 with the output read so far. `SandboxedGates` picks the limit from
`Budgets.gateTimeout` (`step_gate_minutes`, or `workspace_gate_minutes` for `chain-gate` and `bench`);
a timed-out gate is run once more, a second timeout halts ("the gate timed out twice"). `ClaudeCli`
launches `claude` under `setsid` and kills the group when no stream line arrived for
`agent_idle_minutes` or the launch passed `agent_max_minutes` (outcome subtype `timeout`, ledger
`kind: watchdog`); the retry is a fresh session, never `--resume`, at most twice and without the
backoff a crash gets, since a hang is not an outage. The usage-limit sleep is exempt.

`run-chain` holds an exclusive `RandomAccessFile.lock` on `<state>/<topic>/run.lock` and on
`<state>/agentctl/machine.lock` (the pid and start time are written into them); `restack`, `rollback`
and `feature-finish` hold the topic lock. SIGINT and SIGTERM stop the registered process groups
(`Supervisor`), append `{kind: interrupted, key}`, keep `current.json` and exit 130. `status.json`
(atomic temp-and-rename; refreshed from the stream at most every 30 s and at every launch, gate and
sleep) feeds `agentctl status`, which reports `DEAD` for a dead pid unless the state is an end state.

**Why:** a lock file with a pid and a liveness check goes stale and races; an OS lock cannot. fcntl
locks belong to the process, so a second lock inside it succeeds and closing any descriptor of the file
frees it: the holder never reads its lock file, and the tests hold the lock from a second process.
`run.sh` stays a zsh parent of bubblewrap ([[workflow_sandbox_findings#Findings that shape the design|finding 23]]):
killing the group takes the wrapper and the sandbox together. The idle limit defaults to 15 minutes
because a package's test run inside an agent's Bash is silent on the stream for minutes. Accepted
residual risk: `git`, `gh` and `flutter pub get` calls through `Process.run` have no timeout yet.

## W63: Infrastructure failures are retried; GitHub display never stops a run; every exit is a report

*U · accepted · 2026-10-04*

`runGh` threw on any non-zero exit and `ChainRun.run` caught only `Halt`, so a dropped connection ended the
process with exit 2: no halt report, no `agent:halted` label, and `feature-run` stopped. Now `retryInfra`
(`retry.dart`) retries a failure the raiser marked `GateError.transient` (`transientText` over the output of
`gh`, `git` or pub, never over the command line) at 5 s, 15 s, 45 s, then every 2 min until
`budgets.infra_retry_minutes` (30), then throws `InfraFailure`. It wraps `runGh`, `Repo.fetch`, `Repo.push`
(which no longer returns `false`: a rejected push or a refused credential throws at once, an outage becomes an
`InfraFailure`) and `flutter pub get`; a retry that was needed is a ledger record `{kind: retry}`. A retried
create is idempotent: `createPr` and `createIssue` look the object up first, `commentPr`, `commentIssue` and
`review` end in a hidden marker and look for it first. `postReview` reads the inline comments back and
re-posts, then folds into the review body, any finding missing.

`ChainRun` splits GitHub writes. **Critical** ones (finding or opening the PR, the review, the spec-defect
issue, `markReady`) propagate `InfraFailure` after the budget. **Display** ones (PR body and labels, checklist,
card, feature PR list, halt comment) run under `InfraRetry.display`, two tries, and a failure only sets
`<state>/needs-sync`; `syncGitHub` recomputes all of them from current state at every step end, halt and
wrap-up, and at the start of a run that finds the flag. `run` turns an `InfraFailure` into
`Halt(infra: true)` ("GitHub unreachable"), a `GateError` after preflight into a plain halt, and any other
exception into an infra halt with its stack in `<state>/crash-<time>.log`; `reportHalt` never throws. An infra
halt keeps `current.json`, adds `infra: true` to the ledger `halt` record and exits 3; `featureRun` and
`just chain` re-run a 3 once. An agent launch that crashed before any API call restarts under a new session id
with the same prompt, since there may be no session to resume.

**Why:** an outage is not a defect of the work, so it waits and then asks for a re-run, not for a fix. The
marker is a per-call random nonce rather than `<chain>:<key>`: a halt can legitimately repeat for one key, and
a marker shared by two comments would make the retry of the second skip it. `GateError.transient` is set where
the output is at hand because an issue number in the args (`gh issue view 502`) must not look like a 502.
Display writes get no 30 minutes because nothing waits on them; the zone value that gives them two tries lets
the same `GitHub` interface serve both kinds.

## W64: State files are atomic; a halt is remembered; only a warm session is resumed

*P · accepted · 2026-10-04*

State files were written with `writeAsStringSync`, so a kill mid-write left a truncated file; `InProgress.load`
tolerated that, but the review state, `disputes.json`, the ledger and the bench file did not, and every later run
crashed on `jsonDecode` until someone deleted the file. `state_file.dart` now has `writeAtomic` (temp file, flush,
rename), `appendLine` and `readJson`, which renames a damaged file to `<file>.corrupt-<time>`, logs one line and
reads it as absent. Every state file uses them; `Ledger.read` skips a line that does not decode and counts it
(`skippedLines`). Quarantined files are never removed automatically.

`runAgent` appended its ledger record after the run, so a killed orchestrator's tokens never counted against
`phase_tokens` or the chain budget. It now appends `{kind: launch, launch: <id>, key, role, rung, attempt,
session}` before each launch (the id is also on the `agent` record: a resumed session shares one transcript, so
the session id cannot pair them), and `reconcileLedger` at the start of a run gives every unpaired launch with a
transcript an `agent` record of subtype `interrupted`, charged the transcript's usage minus what the session's
other records already hold. It is not an overrun.

`reportHalt` cleared `current.json`, so a halted chain re-run with nothing fixed started the unit again at rung 1:
five PRs show a resume that halted again within 5 s to 3 min, and one re-climbed a five-rung ladder. A
non-infrastructure halt now writes `halt-<chain>.json`: the head, a hash of the uncommitted tree (`git status`
plus the diff and the untracked files' bytes, since the status line alone does not change when a modified file is
edited again), a hash of the step file or chain directory, the report, and `exhausted`. Preflight compares the
hashes, never timestamps, before the first network call: all equal prints the report and exits 1; anything
different, or `--retry` (`RETRY=1` in `just chain` and `just feature-run`), runs on. A retried halt, on an
unchanged tree, starts at the unit's gate, tolerates the dirty tree it left, and a spent ladder gets one attempt
at rung 5 without the diagnosis. The memory is deleted once preflight has passed, not when it is read, so a
restart for a changed agentctl (exit 75) still finds it. Infrastructure halts and preflight `GateError`s are not
remembered.

An interrupted session was always resumed, although W52 established that a resumed session with a cold cache
pays for the whole conversation again. `InProgress` carries `savedAt`, refreshed at every save and by the status
heartbeat; `climb` and `runFixed` resume only within `budgets.resume_within_minutes` (5) of it, and otherwise start
a fresh session at the same rung and attempt number, told that an earlier one was stopped. `climb` adds the work so
far; `runFixed` does not, since the roles that run there only read. A record without `savedAt` counts as cold.

**Why:** all of it is machine-local convenience. Git trailers stay the only source of truth for what is done, and
every file here can be deleted without losing work. The halt memory compares content, not time, so it can neither
swallow a real fix nor re-run a known failure. `RETRY=1` exists because a halt can be a flake no file records.

## W65: Gates judge the agents' work; a human may overrule one verdict once

*P · accepted · 2026-10-04*

13 of 34 halts were a gate or the orchestrator misreading correct work, and `agentctl` was patched mid-chain at
least six times to get moving. Five causes are closed in code. `check` builds its changed paths from
`StepContext.agentChanges()`: the paths of the step's commits whose `Agent-Phase` is not `human`, the uncommitted
tracked changes, and untracked files under `packages/` or `apps/` only; paths under `protectedPaths` (now in
`protected_paths.dart`, which both layers import) are dropped, since agents cannot write them. An untracked file at
the root is the sandbox's placeholder, absent on the real disk, and `Repo.commit` still halts on a real stray one.
`forbid:` is matched against the lines added to the step packages' `lib/`; the new `forbid_tests:` also covers
`test/`, and both must compile (`plan-check`). `Repo.commit` restores a tracked out-of-scope file that is generated
(`isGenerated`), under `docs/bases/` or `docs/.obsidian/`, or under `coverage/`, with `git checkout` (one log line
each, a `reverted` ledger record) when nothing else is out of scope; a hand-written or untracked file still halts
and nothing is restored then. `red` fails a step with `goldens:` whose package lacks a `dart_test.yaml` that tags
`golden` (`golden_setup`), and the test-writer may write that file. A spent ladder, two disputing agents and a
second test dispute put the last agent's `summary` and `notes` in the halt report.

An operator may overrule one gate verdict: `--override=<CC-SS>/<red|green|polish|check> --reason=<text>`
(`just OVERRIDE=… REASON=… chain …`). The halt record (`overridable`, true for a spent ladder or two disputes in a
row) must name exactly that unit; the chain gate, a snap and every halt that is not a gate verdict (protected paths,
secrets, commit scope, an unrunnable gate) are refused with a `GateError` before anything runs. The next
`runGate` for the unit returns a passing verdict without running the gate, writes `{kind: override, key, reason}`,
and the phase commit carries `Agent-Override: <reason>`; the PR body lists the overrides and the PR gets
`agent:overridden`. The override lives in the process only, so it cannot reach another unit, and `just chain`
passes it to the first run only. Commit scope, golden and secret checks still run at the commit.

**Why:** a gate that is wrong should cost a reason on the record, not an edit to the tool mid-chain, and the
reviewer must see where no gate vouched for the work. Replaying a gate is not free, so the override is a verdict
replaced, never a flag that stays. The revert is limited to drift a tool writes, because restoring a
hand-written file would throw away work. **P**: the override and the `forbid_tests:` field are the designer's
proposal, not yet confirmed by the owner.

## W66: The red gate rejects tests that pass or fail on their setup

*U + P · accepted · 2026-10-04*

22 of 49 implementer steps ended in a test dispute and the arbiter ruled the test wrong in 21; each cost a failed
implementer run, an arbiter and a red-fix. The causes are visible in a test run without a model: a missing mocktail
fallback or stub, a missing GetIt registration, localization delegate or theme extension, a pending timer, a case
that passes without the change. `red` (not `--fix`, not `characterize`) now requires **every** planned case to fail:
one that passes is a problem listed under `already_passing`, unless the step names it in the new optional
`passes_at_red:` (`plan-check`: every entry is a case of the step, and at least one case is not listed). It also
classifies each failure from its first error message with the pure `failureKind` (`flutter_tests.dart`; for a widget
test that message is the framework's `EXCEPTION CAUGHT` report, which `TestRun.parse` now keeps from the `print`
events, since the `error` event only says "Test failed. See exception logs above."): `stub`,
`harness` (`harnessErrorPatterns`, one regex and one hint per line), `assertion` or `unknown`. A `harness` failure is
a problem under `wrong_reason` with its hint; `unknown` is accepted and listed under `unclassified`, so the table can be tuned from
real runs. Before the arbiter launches, `ChainRun.arbitrate` runs `t` on the disputed test (the step's test files
when the dispute names none, or names a file the step does not own) and puts the verdict in the brief: the arbiter
cannot run tests, and was ruling on failures it could not see.

A step may have `disputes_per_step` (default 3, `budgets:` in `config.yaml`) arbitrated disputes, not counting `implementer_wrong` rulings; the next one halts.
Three halts came from a second, different flaw in the same step's tests, each needing only another red-fix.

**Why:** a false rejection burns a ladder and a false acceptance costs what it costs today, so an unrecognised error is
accepted, and the patterns are never tuned to make a particular step fail. **P**: the second dispute per step; the
rest follows the owner's decision to make the test-writer's red gate stricter.

## W67: A harness kit in the test-writer brief; scoped, capped lessons

*U · accepted · 2026-10-05*

Red at rung 1 averaged 476k to 525k tokens, more than green: the test-writer was told to find "one existing test next to
where yours go" and copy its harness, and every turn re-sent `docs/lessons/test-writer.md` (about 4k tokens) whole.
The same mistakes recurred after being recorded, and about half of its lessons were facts about the Flutter test harness,
not judgement.

- A step may name an `exemplar:` (one existing `*_test.dart`, at most 200 lines; `plan-check`). The test-writer's brief,
  and only it, inlines it.
- The recurring harness facts live once in `docs/guides/testing.md` under "Harness pitfalls" (at most 60 lines, a test
  holds it under 5,000 characters). The test-writer's brief inlines it for `strict` and `behaviour` steps; the lessons it
  covers are deleted.
- Lessons carry a tag (`harness`, `assertions`, `layout`, `scope`, `docs`, `async`, `general`; none reads as `general`).
  `lessonsFor` returns the newest `budgets.lessons_max` (8) entries whose tag the brief needs plus `general`; the tags
  per brief are decided by `lessonTags`, not by a model. The lesson-scribe must tag each entry. The cap per file is 24.
- `forbid_global:` in `config.yaml` (empty) holds regexes no `lib/` line of any step may add, with a `why`; `check`
  reports a match under `forbidden`. When a lesson is recorded a third time it becomes one of these or a lint.
- The test-writer brief counts toward `brief_tokens` beside the implementer's.

**Why:** facts belong in a guide once, and a lesson that code can check should be checked by code. The owner seeds
`forbid_global`; this change adds none.

## W68: The ladder is configured; a phase that fails the same way stops climbing

*U · accepted · 2026-10-05*

Over 14 chains the test-writer's rung-1 output passed its gate (51 of 57 steps) but was ruled wrong later in 45 % of
implementer steps, and three loops whose gate could not pass (a scanner limitation, a scanner bug, "no test fails")
climbed five rungs and an Opus diagnosis each, 61 % of that chain's cost, while the agents wrote "same result as the
previous attempt". Where a higher rung did help it was one step up.

- `ladder:` in `config.yaml` is the rung list (`haiku`, `sonnet` or `opus`; `low`, `medium` or `high`); no key means the
  five rungs of [[workflow_decisions#W13: Five-rung escalation ladder per phase|W13]]. `roles:` gives a ladder role
  (`test-writer`, `implementer`, `lint-fixer`, `fixer`) a `start_rung` and a `max_rung`. The test-writer starts at rung
  2. Reviewers, skeptic, arbiter and scribes have fixed models and no rung range.
- A gate failure has a **fingerprint** (`GateOutcome.fingerprint`): a hash of the verdict without the report path, the
  gate name and the `agent_*` keys the orchestrator adds. Identical to the previous attempt's: the rest of that model's
  rungs are skipped, the climb continues at the first rung of another model, and the next brief says nothing the gate
  can see has changed (and offers `test_dispute`). Seen `budgets.stuck_after` (3) times in a phase, or identical with no
  other model left: the phase halts as **stuck**, an overridable halt ([[workflow_decisions#W65: Gates judge the agents' work; a human may overrule one verdict once|W65]]),
  without the diagnosis. Different failures climb as before.
- The diagnosis runs before the role's last rung when the climb got there with failures to diagnose. The ledger gets
  `no_progress` records (`skip` or `halt`, with the rung and fingerprint).
- `attempts_per_rung` and the run and phase token budgets are unchanged; the default ladder keeps its five rungs until
  the run telemetry says otherwise.

**Why:** a rung is a smarter model, not more of the same, so an unchanged failure is not worth another attempt at the
model that produced it, and a gate that cannot pass is a human's to settle.

## W69: One skeptic per reviewer run

*U · accepted · 2026-10-05*

46 findings went to 46 skeptic sessions: 3.85M tokens, 84k each, and four were refuted. Each session paid the context
floor and re-opened files a sibling had just read, because the findings of one reviewer are about one diff.

- All findings of one reviewer run (a step's spec review, or a quality batch) go to a **single** skeptic, which returns
  `verdicts: [{id, refuted, reasoning}]`. Each `Finding` records its `source` (the step id, or `B1`…); a state file
  without one is challenged one finding per launch as before. Findings of different reviewer runs are never grouped:
  they are about different diffs.
- The brief has the findings as a JSON array and the diff the reviewer got. A run of more than `budgets.skeptic_batch`
  (8) findings is split in order. Skeptics stay serial, read-only, Sonnet medium.
- A finding with no verdict goes to one more skeptic; one still without a verdict **survives** (`skeptic: no verdict
  returned`). A missing verdict used to count as refuted and dropped the finding silently. A verdict for an unknown id is
  ignored and logged.
- The state is saved after every launch, and the ledger gets a `verdict` record (`stage`, `id`, `refuted`, `source`) per
  finding, so the refutation rate can be read instead of inferred.

**Why:** the fresh context that did not write the finding is the point of the skeptic; a fresh context per finding is
not.

## W70: Review fixes are one fixer run each, and a finding it cannot fix is deferred

*U + P · accepted · 2026-10-05*

12 of 34 halts happened in the review stage, and 9 of 42 confirmed findings were fixed by hand anyway. The pin flow
fought the chain's own frozen tests (three halts where the pin contradicted one, one where the pin test was flagged for
deletion by the next review), findings that say "delete this test" hit the drift gate's "tests removed or weakened" four
times, and one finding cost 1.98M tokens across five test-writer rungs and a diagnosis. A human reviews the PR anyway: an
unfixed finding costs a comment, a halt costs a stopped feature run (single halts lasted up to 431 minutes).

- **One `fixer` per finding** (key `review/<stage>/<id>-fix`), replacing the test-writer pin then implementer fix pair
  **(P)**. The `review-pin` commit, the `pin` and `pkg-green` gates and the test-writer's pin paragraph are gone;
  `review-pin` stays in the phase set so old history parses. Findings are never batched into one run: a failure could not be
  attributed, and one bad finding would discard the others' fixes.
- **The gate** is `quick <topic> --since=<head>`. A correctness or spec finding in `lib/` adds `--require-new-test=<package
  dir>`, which fails ("no test was added for the fix") unless the package gained a test declaration, so a regression
  test still comes with every behaviour fix.
- **`remove_tests`:** an optional array on a finding, test names as declared or test file paths, filled only when the fix
  is to delete or rename them. The orchestrator writes it to a file under the state dir's `bin/` (the one directory the
  gate sandbox already binds read-only) and passes `--allow-removed=<file>`; `snapshotRegressions` ignores a deleted file,
  a removed or renamed declaration, and the assertion drop that goes with it, when an entry names it, and nothing else.
  Only a skeptic-confirmed finding can supply the list, and the skeptic's brief shows it. An agent's own `quick` run cannot
  read the state dir, so the brief names the allowed tests and says its run will report them.
- **Rung 2, then deferral.** The ladder stops at `budgets.review_max_rung` (2), without the Opus diagnosis before the last
  rung **(P)**: the finding is left to a person either way. When it ends in a halt that is the ladder giving up (a spent
  ladder, a gate that failed the same way `stuck_after` times, two disputes in a row, a step too big; `Halt.deferrable`),
  the attempt is discarded inside `packages`, `apps` and `pubspec.lock` only (`git restore`, `git clean -fd`, never `-x`),
  an empty `review-defer` commit records it (so a re-run anywhere does not retry), the ledger gets `{kind: deferred, id,
  reason}`, the finding's inline comment gets "**Not fixed by the agent** — <reason>. Left for the reviewer.", and the run
  goes on. The PR body gets a "Deferred findings" table and the PR is still marked ready, with `agent:deferred` beside
  `agent:ready`.
- **Not deferred, still halts:** a protected path, a secret, a golden changed outside snap, an infrastructure failure, the
  chain token budget, a gate that cannot run; and every step phase and the chain gate. The review-fix commit is outside the
  deferral, so a secret found at the commit halts.
- The chain gate after the review runs only if a fix, or a hand fix, was committed; a re-run skips a finding with a
  `review-fix`, `review-defer` or `human` commit.

**Why:** a finding the agent cannot fix cheaply is information for the reviewer, not a reason to stop the feature; and a
fix that must bring its own test needs no second agent to write one first.

## W71: The chain gate tests each package once and skips a package whose inputs did not change

*P · accepted · 2026-10-05*

Workspace gates took 257 of 785 active minutes in the measured chains. The chain gate ran `just test` over every package and
then `flutter test --coverage` again in each package the chain touched, and it ran again in full after every fixer and review
fix, though a fix touches one or two packages. `phasePolish` ran `polish` and always `polish --verify`, two sandbox starts and
two analyzer runs, and each of `restack`, preflight, `everyChainReady` and `featureRun` asked GitHub for the chain PRs one
by one.

- **One test pass.** `workspaceGate` iterates the `packages/*` and `apps/*` members of the root `pubspec.yaml` that have a
  `test/` directory (what `just test` iterates; `tool/agentctl` has its own `just agentctl-test`), serially (a workspace run
  peaks near 15 GB), and runs `flutter test --no-pub --reporter json` in each, with `--coverage` in the packages the chain
  touched. Diff coverage is read from the `lcov.info` of that run (`coverageFromLcov`). `just test` is unchanged for humans.
- **Result cache (P).** A package's tests depend only on their inputs, so `gate_cache.dart` hashes them (`inputHash`: the
  content of every non-ignored file of the package and of the workspace packages it depends on, transitively, plus the root
  `pubspec.yaml`, `pubspec.lock`, `analysis_options.yaml`, `apps/smriti/assets/` and `tool/agentctl/config.yaml`) and stores
  `{hash, coverage, lcov}` for each package that **passed**, per chain, in `<state>/gate-cache/<chain>.json`. A re-run skips a
  package whose hash is unchanged and which has coverage saved when the chain touched it. Content, never commit ids or
  timestamps: fixers leave uncommitted changes between runs. Failures, lint, format and docs are never cached.
- **The first run is always full.** The orchestrator passes `--no-cache` to the chain gate until a chain-gate run is on the
  ledger: rule 4 of the enforcement note, "chain end: every test", holds on a full run, and per-step gates only ran their
  own package. `--no-cache` still records what passed.
- **The cache is writable from the gate sandbox** (`AGENT_CACHE_DIR`, bound read-write by `run.sh`), because the gate binary
  runs in it. Agent-written tests run in the same sandbox and could write it too. That adds nothing they cannot do already, as
  they could make the gate's tests pass directly, and the orchestrator never reads the cache; it is a speed-up for the gate
  only, and a damaged or forged file at worst costs a full run or a skipped re-run of tests the same code just passed.
- **One polish invocation.** `polish --then-verify` continues into the verify checks, reusing its analysis, when nothing is
  left to fix, and returns the `polish-verify` verdict; with diagnostics it returns the `polish` verdict (exit 1) for the
  lint-fixer, and `polish --verify` runs separately after it.
- **One PR query.** `GitHub.findPrs(headPrefix:)` is one `gh pr list --search head:<prefix>` for the whole stack, filtered to
  the prefix and keyed by head branch. `restack`, preflight, `everyChainReady` and `featureRun` read from it (two queries per
  `feature-run`, one at the start and one at the end); `findPr` stays for single lookups.
- The verdict's `cached` and `packages_run` keys are left out of a failure's fingerprint, so the same failure with a
  different amount cached still counts as the same failure.

**Why:** the second pass over unchanged packages is the largest avoidable cost of a re-run, and nothing about it needs a model.

## W72: Agents are not sent back to files their brief already holds

*P · accepted · 2026-10-05*

A run costs turns × context ([[workflow_decisions#W52: Hard per-run token budgets; retries start fresh|W52]]), and a file read
again sits in the context for every later turn. The prompts told agents not to re-open what the brief inlines; nothing
enforced it.

- **The list.** When the orchestrator writes a brief (`StatePaths.writeBrief`: `climb` and `runFixed`), it writes
  `<state>/briefs/<session>.inlined` beside it: one absolute path per line for each file the brief holds **whole** and the role
  cannot edit, from `stepContext` (`StepBrief.inlined`). That is the step file, whole-file `read:` entries and linked notes
  (all under protected paths) and, for the implementer, the step's frozen tests. A `read:` section, a file the role may edit
  (the tool requires a `Read` before an `Edit`), and the test-writer's own tests and exemplar are never listed. The file is
  there for every launch, empty when nothing qualifies; `AGENT_INLINED_FILE` names it in the agent's environment.
- **The hooks** **(P)**. `pre_read.sh` (a `PreToolUse` hook on `Read`, for every role, from the `HEAD` snapshot) exits 2 with
  "`<path>` is already in your brief, in full. Use it from there." when `file_path` is listed and the call has no `offset` or
  `limit`; the message names the file so the agent doesn't retry another spelling, and paths are normalised before comparing.
  `pre_bash.sh` does the same for a writer role's `cat`, `head`, `tail` or `sed -n` whose only file argument is listed.
  Read-only roles are not blocked in Bash: their allowlist already limits them and reviewers open code around a hunk.
  `Grep` and partial reads stay open: an agent may need one line.
- **Brief hygiene.** Briefs no longer carry the rung number, which tells an agent nothing it can act on. When `workSoFar` cuts
  its diff at the cap it keeps whole per-file diffs and lists the files it left out (`capDiff`), so the next attempt reads only
  those. `groundRules` still repeats `prompts/_base.md`: those sentences go when `system_prompt: replace` is the default, not before.
- **`agentctl probe-context <topic> <step> [--role] [--model]`** launches one real one-turn `claude -p` per variant (`append`,
  `replace`, `replace-nosettings` = `--setting-sources` empty) on that step's brief, and prints each variant's first-call
  context, the tools, agents, skills and slash commands in the `init` event, and whether `CLAUDE.md` loaded. It costs tokens,
  so a person runs it and no test does. `replace-nosettings` is worth adopting only if `CLAUDE.md` still loads, the
  `--settings` hooks still fire and the first context falls, and then the generated settings must carry the deny rules
  for generated files that `.claude/settings.json` has today.
- **[[workflow_decisions#W53: Agents start from a small context|W53]] stays open.** `budgets.system_prompt` is still `append`.
  Settling it takes the probe's table recorded as a sandbox finding, then one small real chain with `replace` compared with
  one with `append` (gate failures per step, rungs, disputes, tokens per run); the owner runs that and decides.

**Why:** 11.1k tokens of floor plus briefs up to 15k are re-sent on every turn of every launch, and a re-read of an inlined file
adds its size to each turn after it. Blocking the re-read is free; whether the floor itself can fall needs a measurement first.

## W73: The run record is complete enough to tune from

*P · accepted · 2026-10-05*

The audit rebuilt most of its figures from commit timestamps and PR label timelines because the notes held too little: the
wall clock was the last resume's only, one row stood for several launches, tokens had no split, passing gates and their time
were invisible, and a chain that never reached wrap-up left no note at all.

- **Ledger records.** `ChainRun.run` writes `run_start` first and `run_end` (with `exit`) last; a kill leaves no `run_end`, and
  the span then ends at the last record before the next start. The arbiter's verdict is a `ruling` record
  (`step`, `verdict`); a lesson entry `appendLessons` cannot place, or one a shipped lint rule's `covers` keyword matches (the rule already enforces it, and ws_runner's lesson-coverage test would fail), or one holding a phrase `retiredLessonPhrases` retires for its audience (a planner lesson asking for `removes.tests`, which agentctl derives), is a `lesson_dropped` record with its reason. Gate records
  already carry seconds and packages run and cached; the skeptic's `verdict` records came with [[workflow_decisions#W69: One skeptic per reviewer run|W69]].
- **The note** (`chainRunNote`, from `run_stats.dart`) gains the token split, the run times, `gate_minutes`,
  `deferred_findings`, `overrides` and the Launches, Gates, Review and Disputes tables. Every old key and column stays; `max_rung`
  is the highest rung a unit passed at.
- **Active, halted, slept.** Active is the sum of the run spans minus usage-limit sleeps, halted the gaps between spans, slept
  the sleeps; the PR's cost report shows all three over every run and its table splits tokens in / out / cache. A ledger from
  before `run_start` falls back to the old "this run" clock.
- **Unfinished chains** **(P)**. `reportHalt` writes the note to the state dir and posts Launches and Gates in a `<details>`
  block. `feature-finish` runs after the feature merged, so the worktree is about to go: it copies the note and ledger of a
  chain with none under `docs/specs/<topic>/runs/` into the main checkout's tree, uncommitted, for a person to commit.
- **Reporting bugs.** A commit-scope halt names the step, else the phase (the `Step` trailer is empty, not absent); a halt with
  no unit gets `halt-<n>.md`; a golden two snap commits touch is linked once.

**Why:** tuning ladders, budgets and gates needs where the tokens and the time went, per launch and per gate, for the chains
that halted as much as for the ones that finished.

## W74: Agents may read .env.dev

*U · superseded by [[workflow_decisions#W79: Secrets come from secretspec and the OS keyring|W79]] · 2026-10-15*

The `Read(**/env/.env.dev)` deny in the agent settings went: Claude Code turns a `Read` deny
into a sandbox read-deny, so inside the sandbox `.env.dev` was `/dev/null`. Envied then failed,
the failed build deleted the worktree's `env.g.dart`, and no agent could regenerate `core` (an
injectable registration in `core` halted export_data 02-04/green). `.env.dev` holds dev values
only, meant for dev work. `.env.prod`, `.env.staging` and `tls/` stay denied, `pre_edit.sh`
still blocks editing env files, and `Repo.commit` still halts on any commit carrying a
`.env.dev` value ([[workflow_decisions#W61: Nothing the orchestrator publishes may contain a dev secret|W61]]).

**Why:** codegen in `core` bakes `env.g.dart` from `.env.dev`; an agent that can't read it can't run
codegen there.

## W75: The plan owns dependencies and versions

*U · accepted · 2026-10-22*

A format 3 plan declares each step's `deps:` and `version:` and lists every version in a
`## Versions` table; `plan-check` validates the grammar, the semver step, the first-step rule and
the dependency state (D3–D10). The orchestrator applies them in a deps phase before red and
commits them (`Agent-Phase: deps`); a human step does the same with `step-deps` (D2, D11). No
agent writes a `pubspec.yaml`, `pubspec_overrides.yaml` or `pubspec.lock`: both hooks deny it,
`check` halts on one in the agents' diff, and a missing dependency is a `test_dispute` (D12–D14).
Format 2 plans validate as before (D5). See agentctl_dep.

**Why:** an agent that edited a pubspec could pull any dependency in and bump versions
inconsistently; a plan that names both is reviewable before any agent runs.

## W76: A plan may change a constraint it owns

*U · accepted · 2026-11-09*

A step's `deps:` takes an `upgrade:` list of bare `name:constraint` entries for an existing pub.dev dependency; its section is kept and it never shares a name with `add:` or `remove:` (D4). `plan-check` compares the constraint semantically, in plan order. The deps phase runs `pub remove`, then one `pub add` with upgrades and adds; a version-solving failure halts as a plan defect naming the pinning pubspecs (D18). A workspace-wide `pub upgrade` stays out of scope. See the plan.

**Why:** a plan that owns dependencies must be able to move a constraint it set; otherwise a newer API needs a hand edit outside the workflow.

## W77: A Haiku rung under the ladder; Opus only where it ever passed

*U · accepted · 2026-12-02*

The ladder gains a Haiku medium rung at the bottom and keeps Sonnet low → high → Opus medium →
high above it (six rungs). The lint-fixer starts on Haiku. The implementer starts on Haiku as a
trial for one feature, and goes back to start rung 2 (Sonnet low) unless its pass rate and
review findings hold up. The fixer starts on Sonnet low and the test-writer on Sonnet medium, as
before. The fixer, lint-fixer and test-writer stop at Sonnet high (rung 4), so the diagnosis
runs before their last rung. `review_max_rung` moves to 3 so review fixes still stop at Sonnet
medium. A hard phase for the lesson-scribe is one that passed above the rung it started on, not
rung 3 or higher.

**Why:** across 199 ledgers (5,828 runs), each role's first rung passed 80–94% of launches.
Every launch above a role's start rung cost about 3.5% of spend, and rung 5 never ran. Opus
medium passed 0 of 21 test-writer, 2 of 33 fixer and 0 of 5 lint-fixer launches, most ending in
disputes no model could settle. The money is in the first rungs, where Haiku costs about a
twentieth of Sonnet per token.

## W78: Run cost is priced from Anthropic's list prices

*U · accepted · 2026-12-02*

agentctl prices each run itself from the published pay-per-token prices, held in
`modelPrices` (`tool/agentctl/lib/src/agents/domain/pricing.dart`), not from the CLI's
`total_cost_usd`. Each API call's prompt is charged at its model's rates: base input, cache
reads at the model's own rate, 5-minute cache writes at 1.25x input and 1-hour writes at 2x.
Haiku 5.5's long-prompt prices apply to each call whose prompt passes 100,000 tokens. Output
comes from the result's per-model count. A model missing from the table is charged what the
CLI reports for it. A run killed before its result, and an `interrupted` run the ledger
reconciles, are charged their streamed calls instead of $0.

**Why:** 110 killed or interrupted runs were recorded at $0 although they spent at least $27
(roughly 3% of spend). Earlier Haiku rows carried ten times the Haiku 5.5 price, because the
CLI of the day priced them as Haiku 4.5. Replaying the 137 transcripts on disk gives the same
dollars as the current CLI, so completed runs keep their cost. A stream's per-call output is
counted when the call starts, so a killed run's output is still undercounted.

## W79: Secrets come from secretspec and the OS keyring

*U · accepted · 2026-12-23*

The frontend's `secretspec.toml` (committed) declares every config key with a description and
its plain values per profile (`dev`, `staging`, `prod`; the profile is `ENV`). Only `API_URL`
and `POSTHOG_API_KEY` are vault keys:

- Locally they live in the developer's OS keyring (`keyring://`).
- In CI they come from GitHub Actions secrets (`env://`).

`ws env-defines` runs `secretspec export` and writes `build/env/<ENV>.json` (mode 600, ignored
by git). The recipes pass that file to Flutter with `--dart-define-from-file`, and `Env` reads
`fromEnvironment` constants. envied, `env.g.dart`, `.env.example` and the `.env.*` files are
gone, and so are agentctl's `dev-env` and `env-check`.

For the workflow:

- **No worktree holds a secret file.** `feature-start` copies only `apps/smriti/tls/`.
- **The agent settings deny the read paths.** Denied: `secretspec get`, `export`, `run` and
  `import`, plus `bw`, `bws`, `secret-tool` and `security`.
- **The sandbox can't reach the keyring.** On Linux the Secret Service is a D-Bus socket. The
  agent sandbox blocks Unix sockets, by seccomp or by the `/run/user` and D-Bus read-denies
  (sandbox findings 2 and 24).
- **Tests and lint need no secret,** because `Env`'s defaults equal `[profiles.default]`.
- **`SecretSet` takes its values from `secretspec export`** with `--reason` (the vault keys the
  manifest declares without a default). It still adds the `tls/` keys and the orchestrator's
  credentials. It reloads when the manifest changes. If secretspec can't supply the values, it
  warns on stderr and scans what it has.

`pre_edit.sh` still refuses `.env*` edits, and `pre_bash.sh` still blocks `ENV=prod|staging`.
This supersedes [[workflow_decisions#W74: Agents may read .env.dev|W74]] and the `.env.dev` half
of [[workflow_decisions#W51: Worktrees get the checkout's .env.dev and TLS certificate|W51]].

**Why:**

- **Drift.** The `.env.*` files and `.env.example` drifted, and nothing checked them against
  each other.
- **envied broke builds and leaked values.** It needed codegen on every `ENV` switch. Its
  build_runner cache hid value changes. A sandbox that couldn't read `.env.dev` deleted
  `env.g.dart` and broke `core` (W74). And `env.g.dart` shipped dev values in git (sandbox
  finding 18).
- **The keyring beat Bitwarden.** A self-hosted Bitwarden was tried first. Its CLI's session
  token had to be unlocked again after every reboot and in each shell, with different glue per
  OS. The keyring is already unlocked at login on Linux, macOS and Windows.
- **No runtime option exists.** secretspec has no Dart SDK, and a Flutter app can't read a vault
  at runtime, so values enter at build time. They stay in the shipped binary: the vault keeps
  them out of git and worktrees, not out of the app.
