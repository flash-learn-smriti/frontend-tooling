---
name: plan-feature
description: Turn docs/specs/<topic>/requirements.md into a test-first task-chain plan — interrogate the user until nothing is ambiguous, lock every answer in a decision note, pin acceptance examples as behaviour notes, explore the codebase, then write plan.md (Decisions, Chains) and the step files `just chain` executes. Planning only; writes no product code. Run inside the feature worktree.
argument-hint: <topic>
disable-model-invocation: true
model: opus
effort: high
---

# Plan a feature into test-first task chains

Your only job is to **interrogate the user** and **divide the work**. You write markdown under
`docs/specs/<topic>/` and nothing else. No product code, no `lib/**` or `test/**` edits, no commits.

Topic: `$ARGUMENTS`. If it's empty, ask for one.

You run **inside the feature worktree** (`…/<repo>-wk-<topic>`, branch `feat-<topic>`). If the
current directory isn't it, tell the user to run `just feature-start TOPIC=<topic> ISSUE=<n>`
from the main checkout and start `claude` in the worktree it prints, and stop. If
`docs/specs/<topic>/requirements.md` doesn't exist, tell them to run `just spec NAME=<topic>
ISSUE=<n>` in the worktree and fill it in, and stop.

`docs/guides/planning.md` is the canonical description of the spec format, the step
frontmatter, step size, the `tdd` modes and the chain run. Read it now; don't restate it in the
plan. Read `docs/lessons/planner.md` too — earlier chains' planning mistakes.

**Which repo.** The host is the repo the worktree belongs to, and its `tooling.yaml` says what is
where. This skill names the frontend's paths. In `frontend-tooling` itself: `tool/agentctl` is
`agentctl`, the only package an agent step may name; `ws_runner/`, `scripts/`, `claude-marketplace/`
and the rest of `agentctl.protected` are human steps; a `docs/guides/` or `docs/lessons/` file the
repo lacks is read from `../frontend/`, and never listed in a step's `read:` or `exemplar:`, which
take paths in the host only. It has no UI, so skip breakpoints, goldens and `.arb` files.

## Phase 1 — Grill (do not skip, do not rush)

Set **Status** in `requirements.md` to `Planning`. Read the requirement and every image in the
folder. Then attack it. Assume the requirement is incomplete and internally inconsistent until
proven otherwise — it usually is.

Ask about, at minimum:

- **Contradictions** — two lines of the requirement or a line and a wireframe that can't both
  be true. Quote both and make the user choose.
- **Unstated states** — empty, loading, error, offline, first-run, one-item, hundreds-of-items.
- **Breakpoints** — what changes between mobile and desktop, and what doesn't.
- **Deletions** — what existing behaviour, widget, route, string or table this replaces or
  kills. Removal is the most under-specified part of every redesign.
- **Boundaries** — which package owns each new thing, and what crosses a feature boundary.
- **Scope cuts** — what is explicitly *not* in this change.
- **Acceptance examples** — every functional requirement needs at least one Given/When/Then.
  Draft the missing ones yourself and have the user confirm or correct them; they become the
  test cases, so vagueness here becomes a wrong test later.

How to ask:

- **Lead with your recommendation** so the user answers by exception: "I'd do X because Y —
  object?" Batch related questions; don't drip one at a time.
- Use `AskUserQuestion` for genuine either/or choices; plain prose for anything that needs a
  real answer.
- **Push back.** If an answer conflicts with an earlier one, or with how the codebase works,
  say so and re-ask. Do not quietly reconcile it yourself.
- Keep going until you can write every step — and every test case — without guessing.
  Stopping early is the one failure mode that matters here: every ambiguity you leave becomes
  a wrong test, and a wrong test becomes a wrong implementation.

Write each confirmed acceptance example as a behaviour note, one file each (`A1`, `A2`, …; see
**Notes** in Phase 3), and list them under `requirements.md`'s **Acceptance examples** as one
link per note. Fill the sections the user left empty with what you settled — it is the
human-readable record — and link spec notes from the requirement text too.

## Phase 2 — Explore

All codebase exploration goes through the project's **`explorer`** agent (`subagent_type:
"explorer"`, pinned to Haiku) — several in parallel for independent questions. Never use the
built-in `Explore`, `general-purpose` or `Plan` agents (they run on your model), and don't
`Grep`/`Glob`/`Read` `lib/`, `test/` or package `AGENTS.md` files yourself: that is the expensive
path this delegation exists to avoid. This holds in every phase — a question that comes up while
writing steps or fixing plan-critic findings (an `exemplar:` candidate, a symbol's importers, a
signature for `stubs:`) goes to `explorer` too.

Ask concrete, self-contained questions — it starts with none of your context: where a widget
lives, how a feature registers its DI scope, which packages import a symbol you plan to delete,
what the reference implementation in `packages/feature_deck/` does, the shortest existing bloc
test under 200 lines, the rules, barrel, DI and scope names in a package's `AGENTS.md`. Ask for
`file:line` in the answer. If a report is thin or ambiguous, send a narrower follow-up question
rather than reading the files yourself.

You read only the spec, `docs/guides/planning.md`, `docs/lessons/planner.md` and the
`docs/guides/*.md` sections the plan will cite. Record everything you learn in **Facts found
while planning** so no agent re-derives it.

## Phase 3 — Write the plan

`docs/specs/<topic>/plan.md`, with `format: 4` in its frontmatter:

- **Decisions** — a list of links to decision notes, `D1`, `D2`, …, one note per answer you
  extracted. Mark decisions *you* made without the user with *(planner)* at the end of the
  note's body — they will audit those.
- **Facts found while planning** — what Phase 2 turned up, with `file:line`.
- **Chains** — `| Chain | Directory | What | Packages |`, then one line per step file.
- **Versions** — `## Versions`, `| Package | From | To | Step |`, one row per package per chain;
  choose patch, minor or major per `docs/guides/code_style.md#Versioning`
  ([[planning#Dependencies and versions]]).
- Any feature-wide rules (performance budgets, shared naming) the steps cite.

**Notes.** Create `docs/specs/<topic>/notes/<snake>.md` (frontmatter `tags: [spec-note]`,
`topic`, `kind`; template `docs/_templates/spec_note.md`) for every entity, component, rule or
term used across ≥ 3 of the spec's files. Acceptance examples and decisions are notes too:
`kind: behaviour` in `a<n>_<slug>.md` and `kind: decision` in `d<n>_<slug>.md`, each with its
`id:` (`A3`, `D2`) in the frontmatter (templates `spec_behaviour.md`, `spec_decision.md`), linked
from `requirements.md` and `plan.md` respectively with the id opening the alias. A note's text
lives only in the note: link it, never copy its lines into another spec file. Link it path-qualified —
`[[specs/<topic>/notes/<snake>|Label]]` — on the first mention in each file that uses it, so the
step briefs inline it for the agents. **Facts found while planning** keeps only what isn't about
a note. `plan-check` fails the hand-off when a backticked PascalCase identifier repeats across
three files without a linked note. Details: [[planning]] (copy the rule from there, not this
skill).

**Self hosting.** When `requirements.md` has `self_hosting: true`, an agent step may name
`packages: [tool/agentctl]` and list non-lib `files:` under it (prompts, templates, hooks,
`config.yaml`); its `verify:` names `_test.dart` files, never the whole suite. Without the flag
those steps are human steps ([[planning#Self hosting]]).

**Human steps.** A step that changes `tool/`, `.claude/`, `docs/`, `justfile` or the root
`pubspec.yaml` gets `runner: human` — agents never write those paths, except `tool/agentctl` under self
hosting (see **Self hosting** above) — and so does every other step of its chain (chains don't mix runners). Link the procedure from the plan's intro:
`[[specs/<topic>/notes/human_chain|human chain]]`, a note holding the steps for running one;
its first command per step is `just step-deps TOPIC=<topic> STEP=<CC-SS>`.

`docs/specs/<topic>/chains/NN-slug/CC-SS-slug.md` — one per step, frontmatter exactly as in
`docs/guides/planning.md`, then `## Goal`, `## Do`, `## Don't`.

The spec is part of the `docs/` Obsidian vault (`docs/guides/documentation.md`). In prose, link
with wikilinks: `[[specs/<topic>/requirements|requirements]]` from the plan, `[[architecture]]`,
`[[testing#Goldens|goldens]]`. **Never** in the places `agentctl` parses: step frontmatter (`read:` takes repository
paths such as `docs/guides/forms.md`), a note's `id:`, the requirements
metadata table or Progress block. Diagrams are mermaid; wireframes stay in
`docs/specs/<topic>/assets/`. Run `just docs-check` with `just plan-check` before hand-off.

Designing a step:

- **One agent run's worth for Sonnet at low effort, with nothing but the brief.** Each run has a
  hard token budget, so `plan-check` enforces the size: one package, one test file of ≤ 6 cases (an `integration_test/` file ≤ 4),
  ≤ 3 `files:`, ≤ 6 **Do** bullets, and an implementer brief within `budgets.brief_tokens`
  ([[planning#Step size]]). Split anything larger. Prefer vertical slices a test can pin (use
  case + its repository method) over horizontal ones (all entities, then all DAOs).
- **`files:`** lists the hand-written `lib/` files the step creates or changes; the `check` gate
  fails any other. **`read:`** is inlined into every brief: name the guide *section* the step
  needs (`"docs/guides/testing.md#Property tests"`) rather than a whole guide, and leave out
  package `AGENTS.md` files (they load by themselves).
- **`exemplar:`** on every `strict` and `behaviour` step in a package that already has tests:
  one short existing test (≤ 200 lines) of the same kind — a bloc test for a bloc step, a widget
  test for a UI step. The test-writer's brief inlines it, so it copies the harness instead of
  hunting for one. Pick the shortest that shows the mocks, fallbacks and pumping the step needs.
- **Tests first, so design them first.** `tests:` lists every case, each named for the
  behaviour it proves and citing its acceptance example: `"emits empty when the deck has no
  cards (A4)"`. A case that can't fail against a stub (`"renders"`, `"works"`) is useless.
  Cover error and edge paths, not just the happy path.
- **`stubs:`** declares every new public symbol those tests touch, with exact signatures —
  it's the contract between the test-writer and the implementer.
- **`version:`** on the chain's first step touching each package (the Versions row's `To`);
  **`deps:`** for every dependency a test or **Do** needs (grammar in `planning.md`), including
  `dev:fuzz_support` for property cases in a package without it. A step that needs a raised,
  lowered or tightened constraint on an existing dependency lists it under `upgrade:`, never as
  `remove:` + `add:`. Agents never write either.
- **`runner`:** omit it (agent) unless the step is under a protected path — see **Human steps**.
- **Properties:** every new pure function, mapper, converter or DAO round trip gets ≥ 1
  `fuzzProperty` case (rules: `docs/guides/testing.md`, *Property tests*). Tests that pin
  behaviour the code already has use `tdd: characterize`: no `stubs:`, no `lib/` change, no green.
- **`tdd`:** `strict` for logic, `behaviour` for UI (assert states, dispatched intents,
  breakpoint differences — never pixels), `none` only for pure deletion/move, `refactor` for
  moving and splitting code with no behaviour change (no `tests:`, `stubs:`, `goldens:` or
  `passes_at_red:`; the implementer may restructure tests but no case name may be lost).
- **`passes_at_red:`** only for a case that legitimately passes before the change because it pins
  behaviour that must not change. Red requires every other case to fail on a stub or a wrong
  value, so give the test-writer cases that can: never list one to excuse a vacuous test, and
  leave at least one case off the list.
- **`goldens:`** on every step that changes how a page or `design` widget looks — pixels are
  pinned there, never in `tests:`. That step's `flutter test` verify adds `--exclude-tags golden`
  (green runs before snap renders the images). **Performance** requirements become count budgets in
  acceptance examples (rows, queries, builds, states), never times; optional `bench:` files
  add report-only timings.
- **Do** is exhaustive: exports, DI registration, route entries, both `.arb` files. **Don't** names the specific wrong
  turns an implementer would otherwise take. Deletions, moves and barrel exports are not Do bullets: write them as `deletes:`, `moves:` and `exports:`, which the check and green gates verify.
- **`verify:`** runnable commands scoped to the step: `flutter test` of the step's test files
  (never a whole package or folder), `dart analyze`. For an `integration_test/` file the form is `cd <pkg> && flutter test --no-pub -d linux integration_test/<file>_test.dart`, in a package with `linux/`, and its cases pass `timeout: const Timeout(Duration(minutes: 5))`. No codegen.
- **`forbid:`** turns the checkable part of **Don't** into regexes no line added to the step's
  packages' `lib/` may match (`'\bprint\('`, `'Colors\.\w+'`, a deleted symbol's name). Keep
  them narrow: a pattern that also matches legitimate code halts the run. Test files are not
  checked; list a pattern that must hold in `test/` too under **`forbid_tests:`**. Both must
  compile as a `RegExp`.
- Every step leaves its package green and the packages depending on it compiling. Change a
  public API additively: add the new API, migrate each dependent package in its own step, then
  remove the old one. Order chains so each is
  independently reviewable and ends green; removals usually go first.

## Phase 4 — Check the plan

1. Run `just plan-check TOPIC=<topic>` and fix every issue it reports until it passes.
2. Spawn the **`plan-critic`** agent on the topic. Fix every blocking finding (re-grill the user
   if a finding exposes a real ambiguity); weigh the minor ones. Re-run `just plan-check`.
3. Set **Status** in `requirements.md` to `Planned`.

## Finish

Show the user the decisions, read from the decision notes, and the chain breakdown, and call
out explicitly:

- decisions you made on their behalf (*(planner)* notes);
- what the plan-critic flagged and what you changed;
- anything still unresolved and which step will hit it;
- where you disagree with the requirement as written.

Then hand off with the exact commands: **`just publish-plan TOPIC=<topic>`** (commits the plan,
creates a sub-issue per chain and the draft feature PR), then **`just chain TOPIC=<topic> N=01`**
— one chain per run. You don't commit or run the plan yourself.
