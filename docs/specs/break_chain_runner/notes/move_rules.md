---
tags:
  - spec-note
topic: break_chain_runner
kind: rule
---
# Move rules

How a collaborator comes out of `run_chain.dart` in a `tdd: refactor` step.

## Facts

- Cut the listed methods out of `ChainRun` and paste them into the new class unchanged. The
  only edits allowed in a moved body: a call to another collaborator gets its field prefix
  (`climb(` → `ladder.climb(`), a now-public method loses its underscore, and a renamed state
  member uses its [[specs/break_chain_runner/notes/run_access|RunAccess]] name.
- `ChainRun` builds the collaborator in a `late final` field from its own fields (interim
  wiring, replaced by the container in chain 07). Every remaining caller in `ChainRun` and in
  earlier collaborators calls it through that field. No delegate method is left behind,
  except the public forwards named in [[specs/break_chain_runner/notes/chain_run|ChainRun]].
- The class carries its run-scope annotation from the step that creates it; the step commits
  the regenerated container config in `lib/src/core/di/` (run `dart run
  tool/agentctl/bin/gen.dart tool/agentctl` from the repo root before the self-check).
- The class imports another area only through its `domain/`, plus legacy files
  (`orchestrator/`, `commands/`, `lib/src/*.dart`); never another area's `data/`.
- Move the tests listed for it in [[specs/break_chain_runner/notes/test_slices|test slices]] in the same step, word
  for word: only imports, the harness call and a receiver may change. Each new test file
  repeats `run_chain_test.dart`'s `main()` preamble verbatim (`late Fixture f; late Directory
  origin; late StatePaths paths;`, its `setUp` with `chainFixture()` and its `tearDown`).
- Its pubspec version is not bumped unless the step's Do says so.

## Decisions

D10, D11, D16, D20, D21
