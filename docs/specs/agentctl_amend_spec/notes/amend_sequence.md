---
tags:
  - spec-note
topic: agentctl_amend_spec
kind: rule
---
# amend sequence

What happens, in order, when the arbiter rules `spec_wrong` on a dispute of phase `<phase>` (a test dispute in green, a gate dispute in red or check) in a step with no `amend` commit. Any refusal stops it where it is, leaves no write behind, and the phase halts as today ([[specs/agentctl_amend_spec/notes/amendment_limits|amendment limits]]).

1. `PlanAmender.propose` launches the plan-amender for `<phase>` and parses its [[specs/agentctl_amend_spec/notes/amendment|Amendment]].
2. `PlanAmender.apply` checks the edits against the limits, using the files as they are on disk.
3. It writes every edit, then runs `PlanChecker.issues()`. On any issue it writes each edited file back as it was (and deletes none), then refuses.
4. When the disputed step gains `add:` entries, it applies just those through `DepsApplier`, runs `dependencies.resolve('<id> amend')`, and commits only the pubspecs and `pubspec.lock` as `build<scope>: <id> amended deps` with `Agent-Phase: deps`. `pub add` runs inside `infra.run`, as in the deps phase, and a failure writes the step files back and refuses. A `Halt` from `resolve` halts the run with the edits uncommitted; preflight's dirty-tree check then stops the next run for a human.
5. It commits only the edited step files as `docs(<topic>): <id> amend the spec`, with `Agent-Phase: amend`, `Agent-Step: <id>` and the summary as the commit body. So `amend` is the step's last commit. The phase's own uncommitted work stays in the tree.
6. It reloads `plan` and `chain` from disk into the run state and returns the commit's sha.
7. [[specs/agentctl_amend_spec/notes/spec_disputes|SpecDisputes]] stores `{sha, summary}` under `amendment` in the step's last `disputes.json` entry, and opens the amended issue.
8. Green runs `redFix` with the [[specs/agentctl_amend_spec/notes/ruling_text|ruling text]] of that entry, then climbs again from the disputed rung with that text plus the corrected note. Red and check climb their ladder again gate first, on the reloaded step, with no red-fix.

## Decisions

D6, D7, D8, D12, D19, D21.
