---
title: Deliberately not included
aliases:
  - not included
  - frame timing
tags:
  - workflow
status: current
related:
  - "[[agentic_workflow]]"
---
# Deliberately not included

Ideas the [[agentic_workflow]] considered and left out, and what it borrowed instead.

| Idea | Why not |
| --- | --- |
| Test-writer that waits for the implementer | Needs agent teams (experimental, can't resume, about 7× the tokens). Fresh agents already give context isolation. |
| One test per red/green cycle | About 12+ agent spawns per step instead of 2; not worth the cost. |
| Per-step LLM reviewer | Replaced by the deterministic check phase and the Sonnet [[workflow_roles_and_models#spec-reviewer|spec-reviewer]] and [[workflow_roles_and_models#quality-reviewer|quality-reviewer]] at chain end. |
| Haiku `runner` relaying gate output | Pure waste plus a misreporting risk; the orchestrator runs gates itself. |
| Orchestration by prompt or skill | Unreliable triggering. Skills are used only when you're present. |
| In-session Workflow tool | It can't run shell, which forced the runner. |
| Screenshots in PRs | Replaced by goldens: the chain PR's **Files changed** shows every rendered golden with GitHub's image diff (swipe, onion skin). No image host needed. |
| A model judging goldens | Whether pixels are right is a human call; a vision pass costs tokens and isn't deterministic. You judge them by merging. |
| Timing gates | Back-to-back runs of unchanged code spread about ±15 % on this machine (measured 2026-09-28). Timings are report-only; budgets that gate are counts. |
| Frame-timing integration tests | Deferred; see [[#Frame timing (deferred)]]. |
| Parallel chains or features | Out of scope for now. The worktree-per-feature naming already allows it later. |
| CI on `dev` / `feat-*` | GitHub plan limits. |
| tdd-guard | No Dart support, and a model call on every edit. Its idea is covered by phase-aware path guards. |

## Frame timing (deferred)

Frame-timing `integration_test`s (profile mode, `traceAction` → `TimelineSummary`) are left out. They can't be made deterministic, only repeatable enough on one controlled machine. A future attempt needs all of these:

- a **profile (AOT)** build, and one discarded warm-up pass per scenario for shader compilation
- an **exclusive** run after the chain gate: nothing else running, `performance` CPU governor, turbo off, pinned cores (`taskset`); the governor needs root, so a helper only the orchestrator calls
- **headless Xvfb inside the gate sandbox** at a fixed resolution. It now exists for device runs ([[workflow_enforcement#Device tests]]; [[workflow_sandbox_findings]] finding 31), so a timing run no longer needs it built. It renders in software, which is less realistic but far more consistent, and it keeps the host X11 socket denied ([[workflow_sandbox_findings]] finding 2)
- seeded in-memory data, a fake clock, no network or analytics, a fixed window, and scripted gestures (fixed fling velocity and distance)
- measures that tolerate noise: missed-frame count and p90/p99 build and raster times, median of 5–10 runs, a noise band from their MAD plus an absolute floor; never the mean frame time
- **per-machine baselines** keyed by a hardware and OS fingerprint, report-only until the ledger shows the spread, and a single rerun before any gate would ever halt
- **never in CI**: shared runners with no GPU give timings comparable to nothing. CI could later run the same flows as functional smoke tests with no timing assertions.
- answered probe: the app's VM service is reachable over loopback and Xvfb starts under `bwrap --unshare-net` ([[workflow_sandbox_findings]] finding 31)

## Adopted from community setups

- [obra/superpowers](https://github.com/obra/superpowers): two-stage review, the 5-round escalation ladder, structured agent statuses.
- [Every's compound-engineering](https://github.com/EveryInc/compound-engineering-plugin): the lessons log.
- [HumanLayer ACE](https://github.com/humanlayer/advanced-context-engineering-for-coding-agents): human review on the plan, and after each chain rather than per step.
- [Anthropic, Building effective agents](https://www.anthropic.com/engineering/building-effective-agents): prompt chaining with programmatic gates.
- [AgentCoder](https://arxiv.org/html/2312.13010v3): a separate test designer, with a script (not a model) executing tests.
- [flutter/agent-plugins](https://github.com/flutter/agent-plugins): the Dart and Flutter MCP server. No agent gets one (`--strict-mcp-config`); see [[workflow_enforcement]].
