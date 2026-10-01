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

*U · accepted · 2026-09-28*

A Goal is the workspace-green boundary: full `just test`, lint, format and diff coverage.

## W8: Every branch merges through a GitHub PR

*U · accepted · 2026-09-28*

Every branch merges via a GitHub PR. Chain PRs are squash-merged, and chain branches are kept until the feature merges into `dev`.

## W9: Merging the chain PR is acceptance

*U · accepted · 2026-09-28*

**You** merge chain PRs, and merging is acceptance. The next chain won't start until the previous chain PR is merged.

## W10: Resume the same session after any interruption

*U · accepted · 2026-09-28*

Resume the same agent session after an interruption. On the Max plan, sleep until the limit resets. Human fixes use an `Agent-Phase: human` commit. Edited step files are ignored for finished steps. Rebase onto a moved `feat`.

## W11: GitHub is the backbone; git trailers are the truth

*U + P · accepted · 2026-09-28*

GitHub is the backbone: feature issue, chain sub-issues with links to the spec and plan, draft PRs, inline findings, halt comments, labels. Git trailers are the source of truth.

## W12: /plan-feature runs in the worktree; publish-plan does GitHub

*U · accepted · 2026-09-28*

`/plan-feature` runs inside the worktree. `publish-plan` creates the issues and the draft PR. Rewriting `/plan-feature` is in scope for the build.

## W13: Five-rung escalation ladder per phase

*U · accepted · 2026-09-28*

Escalation ladder per phase: Sonnet low → Sonnet medium → Sonnet high → Opus medium → Opus high with reviewer notes. 5 attempts, then halt.

## W14: Token budget per chain from a two-chain baseline

*U + P · accepted · 2026-09-28*

Token budget per chain: baseline from the first two chains, then 2× the median.

## W15: Deterministic checks replace the per-step LLM check

*U · accepted · 2026-09-28*

The per-step LLM check is replaced by deterministic checks (case names, package scope, `forbid:` patterns, test immutability).

## W16: Two-stage chain-end review with a skeptic

*U + P · accepted · 2026-09-28*

Chain-end review: stage 1 spec (Opus high), stage 2 quality (Sonnet high), a Sonnet skeptic per finding. Correctness fixes go through red/green; convention fixes are made directly.

The part marked **P** (skeptic) was proposed by the designer and not explicitly confirmed.

## W17: Keep the arbiter; one dispute per step

*U + P · accepted · 2026-09-28*

Keep the arbiter. One dispute per step. "Spec wrong" opens a `spec-defect` issue and halts.

The part marked **P** (limit) was proposed by the designer and not explicitly confirmed.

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

*U · accepted · 2026-09-28*

Secrets: worktrees get a **dummy** `.env.dev` generated from `.env.example`, never the real one, so no secret exists there and `env.g.dart` needs no deny. Prod/staging env files are unreadable anyway. `just env-check` verifies without leaking. (Replaces "copy `.env.dev`" after the sandbox finding.)

## W22: Warn past 500 lines; 90 % diff coverage

*U + P · accepted · 2026-09-28*

Warn (not block) past 500 lines. `find` and `cat` allowed. Diff coverage ≥ 90 % at goal and chain gates.

The part marked **P** (threshold) was proposed by the designer and not explicitly confirmed.

## W23: The orchestrator keeps agents working by resuming

*U + P · revised · 2026-09-28*

Keep agents working until the phase passes, and restore context on resume/compaction. **Revised:** the keep-working loop is the orchestrator resuming the same session (a Stop hook is ignored with `--json-schema`, finding 10); the SessionStart hook re-injects the brief.

The original decision was your answer; the revision was proposed after a finding while building and is not explicitly confirmed.

## W24: Lessons log split by audience

*U · accepted · 2026-09-28*

Lessons log split by audience; each role reads only its own file.

## W25: Branch, worktree and ignore naming

*U · accepted · 2026-09-28*

Branch names `feat-<topic>` and `feat-<topic>--NN`, worktree `frontend-wk-<topic>`, `*-wk-*` git-ignored in the mono repo.

## W26: Goals live in step frontmatter and a Goals table

*U · accepted · 2026-09-28*

Goals are a `goal:` field in step frontmatter plus a Goals table. IDs stay `CC-SS`.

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

Lessons files are capped at about 40 entries, with a Haiku merge pass.

## W33: Unix-socket workaround only under AppArmor, with socket denies

*verified · accepted · 2026-09-28*

The sandbox runs with `allowAllUnixSockets` only where Ubuntu's AppArmor restriction needs it, plus read-denies on every host socket path that exists (`/run/user/<uid>`, `/run/dbus`, X11, ICE, container engines, tmux, screen, `ssh-agent`). The SDK and Dart caches are writable. Agents launch with the resolved SDK on `PATH` and `XDG_RUNTIME_DIR` unset.

## W34: Gates run in their own bubblewrap sandbox

*P · accepted · 2026-09-28*

Gates and hooks run agent-written code, so they run in their own bubblewrap sandbox (no network) from a compiled `agentctl`.

## W35: Orchestrator state lives outside the worktree

*P · accepted · 2026-09-28*

Ledger, in-progress record, per-role settings and briefs live in `~/.local/state/agentctl/<topic>/`, outside the worktree.

## W36: Two same-session retries per rung

*P · accepted · 2026-09-28*

Two same-session retries per rung before escalating.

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

Goldens with alchemist. Platform goldens (real text, Linux only, never in CI) and CI goldens (text as blocks, every OS) are both committed, in `<pkg>/test/goldens/{linux,ci}/`.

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

`benchmark()` lives in `test_support` instead of adding `benchmark_harness`: median of 7 batches, one `BENCH` line `agentctl bench` parses. A slowdown is called out above 25 %.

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
