# Planning and the agent workflow

How a feature goes from an idea to reviewed commits. **Plan → divide → delegate**, and every
pass/fail decision is made by `agentctl` (`tool/agentctl/`), not by a model.

```
just spec NAME=<topic> ISSUE=<n>   docs/specs/<topic>/requirements.md from the template — you fill it
/plan-feature <topic>              Opus grills you, then writes plan.md + chains/ (step files)
/run-chain <topic> <NN>            the saved workflow runs one chain end to end
```

## The spec folder

```
docs/specs/<topic>/
  requirements.md          human-first: metadata, progress, overview, requirements,
                           acceptance examples (A1, A2 …), states, out of scope …
  plan.md                  Decisions (D1 …), Facts found while planning, Chains table
  chains/NN-slug/CC-SS-slug.md   one step per file
  *.png                    wireframes
```

`docs/_templates/spec_requirements.md` is the template.
The **Progress** block and the Status / Last updated / PR cells of `requirements.md` are rewritten
by `just progress TOPIC=<topic>` and by the workflow — don't edit them by hand.

## Step files

YAML frontmatter — checked by `just plan-check TOPIC=<topic>` — then **Goal / Do / Don't**.

```yaml
---
id: 03-02                      # CC-SS; matches the file name and its chain directory
title: Variant form create mode
packages: [feature_card]       # every package the step may touch (apps/smriti → smriti)
tdd: strict                    # strict | behaviour | none — see below
workspace_red_ok: false        # may other packages be broken after this step? never on a chain's last step
decisions: [D22]               # rows of plan.md's Decisions table
read: [packages/feature_card/AGENTS.md, docs/guides/forms.md]
stubs: |                       # the public API the tests pin; the test-writer stubs exactly this
  class SearchCards { Future<Either<Failure, List<CardTitle>>> call(String deckId, String query); }
tests:                         # the red phase must produce exactly these cases
  - file: packages/feature_card/test/domain/usecases/search_cards_test.dart
    cases: ["returns titles matching the query (A3)", "returns a Failure when the dao throws"]
verify: ["cd packages/feature_card && flutter test --no-pub test/domain"]
commit: "feat(card): search cards by title"   # no tag — the tooling appends it
---
```

- A case name is the test's description (the reporter's full name may prefix group names).
  Reference the acceptance example it proves, e.g. `(A3)`.
- **Size:** one step is ≤ 12 **Do** bullets and roughly ≤ 300 changed lines. Split otherwise.
- **`tdd` modes**
  - `strict` — logic: use cases, repositories, DAOs, blocs, cubits, formz inputs, pure helpers.
  - `behaviour` — UI: widget tests assert *behaviour* only — what renders in each state, what a
    tap/shortcut dispatches, what differs per breakpoint. No pixel sizes, colours, paddings or
    goldens.
  - `none` — pure deletion, move or rename with no new behaviour. No red phase; the step may
    only *delete* tests.

## The per-step loop (run by `/run-chain`)

| Phase | Who | Gate (`agentctl`) | Commit |
| --- | --- | --- | --- |
| **Red** | `test-writer` writes the listed tests and stubs every symbol they need with `throw UnimplementedError('tdd-stub')` | `red`: tests compile, every planned case exists, ≥ 1 fails, stubs present | `test(scope): pin … [topic CC-SS red]` |
| **Green** | `implementer` makes them pass. It **cannot edit tests** (hook) | `green`: planned tests pass, no test changed since the red commit, no stub left, `verify` passes | — |
| **Polish** | `agentctl polish` runs format + `dart fix`; `lint-fixer` clears what's left | `polish --verify`: analyze + boundaries clean, formatted, every package test passes, test names and assertion counts unchanged, no new `// ignore:` | — |
| **Check** | `step-checker` compares the diff with Goal / Do / Don't / Decisions; one fix round by the `implementer` | green + polish again after a fix | `<commit> [topic CC-SS]` |

A test the implementer believes is wrong → it returns `test_dispute`; an `arbiter` rules; if the
test is wrong the `test-writer` fixes it and `agentctl commit … red-fix` commits only the test
files under the same red tag. One dispute per step. Every phase gets **two attempts**; a second failure **halts** the chain with a
report — nothing half-done is committed.

## Chain end

1. `agentctl chain`: `just test`, `just lint`, format check, coverage ≥ 90 % on every
   non-generated lib file the chain's commits touched. A `fixer` gets two tries if it's red.
2. Review, in parallel lenses over the chain's diff — **correctness** (Opus), **conventions**
   (architecture, DI, l10n, design system, versions), **tests** (vacuous or weak assertions,
   missing cases from the step files). Each finding is attacked by a `skeptic`; only confirmed
   ones reach the `fixer`. Then the chain gate again.
3. `agentctl commit … review` → `fix(topic): chain NN review [topic NN review]` (always made,
   it is the chain's "done" marker) and `agentctl progress`.

## Rules every agent follows

- Only `agentctl` commits. Workflow agents' git is read-only (hook).
- `docs/specs/`, `.claude/` and `tool/agentctl/` are read-only to workflow agents (hook).
- Branch: `feat/<topic>`, created from `main` by `preflight`. Squash-merge the PR.
- **Version bumps:** once per chain per package, in the first step that touches it — minor for
  new public API/behaviour, patch otherwise; `apps/smriti` bumps the build number too.
- **Strings:** every new `.arb` key in both `*_en.arb` and `*_bn.arb` (real Bengali) with an
  `@key` description, then `just l10n`. Deleted UI → deleted keys.
- Widget tests mock blocs/cubits (`MockBloc`/`MockCubit` + `whenListen`) — see [[testing]].

## Running, resuming, debugging

- `/run-chain <topic> <NN>` runs one chain; watch it with `/workflows`. It stops with a report.
- Resume a halted chain by fixing the cause and running `/run-chain` again: `preflight` reads
  each step's state from the commit tags (`done`, `red_done`, `pending`) and skips finished work.
- Every gate writes its full JSON to `.agent/runs/<topic>/` (git-ignored) — read those when a
  relayed summary isn't enough.
- `dart run tool/agentctl/bin/agentctl.dart --help` lists every gate; `just agentctl-test`
  tests the tool itself.
