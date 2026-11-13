---
tags:
  - spec-note
topic: agentctl_repo
kind: rule
---
# Test support

`tool/agentctl/test/support/`: the shared test doubles every test imports instead of the flat
`test/_*.dart` helpers.

## Facts

- Stateful fakes keep the recording API tests assert on (`events`, `prs`, `calls`, `posted`,
  `issues`, `statuses`, …), now `extends Fake implements <Interface>` (`package:mocktail`):
  `support/fake_github.dart`, `support/fake_board.dart`, `support/recording_shell.dart`,
  `support/flutter_shell.dart`, `support/fake_runner.dart`, `support/fake_clock.dart`.
- `support/mocks.dart`: one `class MockX extends Mock implements X {}` per new interface,
  added by the step that adds the interface.
- `support/throwing_github.dart` (`ThrowingGitHub`) and a board twin: test-only wrappers with the
  adapter's method names, each `.orThrow()`, so `github_cli_test.dart` and `board_test.dart`
  keep their assertions after the flip.
- A fake moves in the step that rewires the interface it implements, together with every test
  file importing it; its old `test/_*.dart` file is deleted in that step.
- Only setup and imports change in a test that uses a fake; matchers don't. A receiver built
  inside an `expect(...)`, or a value call that now needs `.orThrow()`, may change (D14).
- `support/function_clock.dart` (`FunctionClock(now, sleep)`, 07-04): a `Clock` over a test's
  own `now`/`sleep` functions, so a helper that took them keeps their exact semantics.
  The refactor gate counts assertions over every `.dart` file under `test/`, helpers included,
  so moving a helper is neutral.
- `test/_fixture.dart`, `_gate_workspace.dart`, `_interruptible.dart`, `_hold_lock.dart` stay
  (real temp repos and subprocess scripts, not fakes).
- New tests mirror `lib/src/` (`test/workspace/data/git_repository_test.dart`).

## Decisions

D13, D14.
