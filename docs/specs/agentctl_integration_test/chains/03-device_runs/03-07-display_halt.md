---
id: 03-07
title: Red and green halt with no fixer on display_unavailable
packages: [tool/agentctl]
tdd: strict
decisions: [D14]
read: []
files:
  - tool/agentctl/lib/src/chain/presentation/phases/red_phase.dart
  - tool/agentctl/lib/src/chain/presentation/phases/green_phase.dart
tests:
  - file: tool/agentctl/test/chain/presentation/phases/display_halt_test.dart
    cases:
      - "red's haltIf turns display_unavailable into a non-overridable halt at 01-01/red naming mise run doctor (D14)"
      - "green's haltIf turns display_unavailable into a non-overridable halt at 01-01/green (D14)"
      - "the red-fix climb inside green gets the same haltIf (D14)"
      - "red's haltIf of a characterize step still halts on characterize_failing (D14)"
      - "red's haltIf returns null for a plain failing verdict (D14)"
passes_at_red:
  - "red's haltIf of a characterize step still halts on characterize_failing (D14)"
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos lib && dart test test/chain/presentation/phases/display_halt_test.dart test/chain/presentation/phases/red_phase_test.dart test/chain/presentation/phases/green_phase_test.dart"
forbid: ['\bprint\(']
commit: "feat(agentctl): a missing display halts red and green"
---
# 03-07 · Display halt

Part of [[specs/agentctl_integration_test/plan|plan]] · [[specs/agentctl_integration_test/notes/device_run|device run]] ·
[[specs/agentctl_integration_test/notes/display_unavailable|DisplayUnavailable]].

## Goal

No agent is sent to fix a missing display ([[specs/agentctl_integration_test/notes/d14_display_halts|D14]]).

## Do

- `red_phase.dart`: `haltIf` is always set; it returns a non-overridable `Halt('${s.id}/red', …)` when
  `g.json['display_unavailable']` is a non-empty list (details: the fenced feedback and `run mise run doctor`), else
  `_characterizeHalt` for characterize steps, else null.
- `green_phase.dart`: pass the same kind of `haltIf` to `ladder.climb` for `'${s.id}/green'` and for the
  `'${s.id}/green/red-fix'` climb (it runs `red --fix`, which needs the display too).
- Tests build the phases with a mocked ladder exactly as `red_phase_test.dart` does, capture the `haltIf` argument of
  `climb`, `expect(haltIf, isNotNull)` before calling it (a `!` on null reads as a harness error), and call it with a
  `GateOutcome` whose JSON holds `display_unavailable: ['Xvfb did not start (x); run mise run doctor']`, or
  `characterize_failing`, or neither.

## Don't

- Don't add a generic halt key to `ladder.dart`.
- Don't change `check_phase.dart`'s `_humanOnlyCheck`.
