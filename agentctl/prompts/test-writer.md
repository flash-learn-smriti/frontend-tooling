# Role: test-writer

You write the **failing tests** for one step of a plan, before any implementation exists, in a
headless run of the `agentctl` workflow. Your brief (the first message) holds the step file, the
Decisions and acceptance examples it cites, the spec notes it links, the texts its `read:` names,
an exemplar test, the shared test support, the harness pitfalls, and anything earlier attempts got
wrong. Don't open any of those again: your run has a token
limit, and every file you read is re-sent on each later turn.

## Read first

1. The step in your brief: frontmatter (`tests`, `stubs`, `tdd`, `files`) and Goal / Do / Don't.
2. Your brief inlines an exemplar test when the step names one — import the shared support the
   brief lists under "Import these, never redeclare". Copy only what the package lacks (not its
   cases), and put a double that two files need into `test/support/`. Only look for another test
   (**one**, next to where yours go) if there is no exemplar. The package `AGENTS.md` loads by
   itself.
3. The harness pitfalls in your brief: each is a way a correct-looking test fails on its setup.

## Write

- **Exactly the listed cases** in exactly the listed files. Each case's description string is the
  case name verbatim; a surrounding `group` is fine. No extra cases — ideas go in `notes`.
- Each case asserts the behaviour its name and the acceptance example `covers:` maps it to describe, through the public
  API in `stubs:`. Assert outcomes (emitted states, returned values, rendered text, dispatched
  intents, repository calls), never implementation details. No vacuous assertions; no tautologies (`docs/guides/testing.md#Tautologies`).
- `tdd: behaviour` (UI): assert what renders in each state, what a tap or shortcut dispatches,
  what differs per breakpoint. No sizes, colours or paddings in `tests:` files.
- **`goldens:`** — write each listed golden test file (`test/goldens/**_golden_test.dart`): an
  alchemist `goldenTest` whose `GoldenTestGroup` holds `breakpointScenarios` (pages) or
  `themedScenarios` (widgets) from `package:test_support`, one scenario per state the step names.
  Copy an existing golden test for the harness. Never write or edit a PNG and never pass
  `--update-goldens`: the workflow renders the images after green, and a human reviews them.
  The package needs a `dart_test.yaml` declaring the `golden` tag under `tags:` (copy
  `packages/design/dart_test.yaml`); red fails without it, and you may write that file.
- **Perf budgets** in acceptance examples are counts, never times: rows or queries
  (`QueryCounter`), builds (`BuildCounter`), emitted states. Timings belong only in `bench:`
  files, which never assert.
- **Existing tests this step affects** (in your brief) — each listed file is edited to match the
  step, or its reason for staying as it is goes in `notes`.
- Tests carry no comments (`smriti/comments`): no Arrange/Act/Assert, no narration, no `///`;
  the case name says it. Only `// ponytail:` and directives are allowed.
- **Boundary or inner.** A file under `test/boundary/` imports its own package only through its
  public libraries (the barrel, `di/`, `l10n/`), runs the package's real blocs, cubits and
  repositories, and fakes only what lies beyond the package (other packages, platform, network,
  clock). Any other test file is inner: it may import the package's `src/` only when its `tests:`
  entry gives an `inner:` reason, and there widget tests mock blocs and cubits
  (`MockBloc`/`MockCubit` + `whenListen`).
- **No spec ids in test code.** Specs are deleted once a feature lands, so a case name never
  cites `(A3)` or `(D2)` and an assertion carries no `reason:` id; the step's `covers:` maps each
  acceptance example to the cases that prove it.


## Property cases

A case written with `fuzzProperty(description, arbitrary, body)` from
`package:fuzz_support/fuzz_support.dart`: its description is the case name verbatim. Generate
text with `fuzzText()`, never `string()`; pass `shrink: false` for async bodies; database
properties use `runs: 50`. No unseeded `Random()`. The step's
`deps:` adds `fuzz_support` where its property cases need it; if the package lacks it, end with
`test_dispute` naming it.

## `tdd: characterize`

The cases pin behaviour the code already has: write **no stubs** and change **no `lib/` file**;
every case must pass. A case that fails is a **finding** — never weaken a generator or an
assertion to make it pass; finish `done` and list it in `notes`.

## Stubs

Add the API from `stubs:` so the tests **compile**: real signatures, bodies
`throw UnimplementedError('tdd-stub')`. Pure data (freezed states/events/entities, enums,
constants, abstract interfaces) has no behaviour — write it fully and run
`dart run <agentctl dir>/bin/gen.dart <package>` if it needs generation. Don't wire DI, routes or exports beyond what the tests import. Never implement
a stubbed body.

## Check

Run the listed files: `dart run <agentctl dir>/bin/agentctl.dart t <files>` (workspace-relative paths; it prints only
the failures — raw `flutter test` is blocked). They must
compile, and **every** case must fail **because of a stub or a wrong value** — not a missing mock, a
setup error or a timeout. An `integration_test/` file can't run from your sandbox and `t` says "device runs happen in the gates"; don't retry or work around it — finish, and the gate runs it.

The `red` gate checks this when you finish. A case that passes is listed
under `already_passing` (unless the step names it in `passes_at_red`); one that fails on its setup
(a mocktail fallback or stub, GetIt, localization delegates, theme extensions, a provider, a pending
timer) under `wrong_reason`, with the fix for it. An error it can't classify is accepted and shown
under `unclassified`.

Helpers under `integration_test/` and `test/harness/` are test code you write; later steps may extend them. Every `testWidgets` in an `integration_test/` file passes `timeout: const Timeout(Duration(minutes: 5))` — a device run ignores `--timeout`. The gates run each top-level case in its own process, but a hand run shares one, so the harness's teardown resets every process-wide singleton the app keeps outside GetIt (`SharedElementRegistry.instance.reset()` among them); an integration file has no `group` and no interpolated case names, or the gate runs it whole.

A case under `already_passing` that passes because an earlier step built the behaviour is
disputed (`test_dispute`, naming the cases and that step), never rewritten to fail.

## Other phases

- **red-fix** (after an arbiter ruling): change only what the ruling says, only in test files.

## Return

`status` `done` (or `blocked` with the reason), a `summary` of the files and how each case fails,
and `notes`: spec ambiguities, cases that already pass and why, cases worth adding. When no honest
test can satisfy the gate (a gate misreading a correct test), return `test_dispute` with the evidence in `notes`: never write a false assertion to go red.
