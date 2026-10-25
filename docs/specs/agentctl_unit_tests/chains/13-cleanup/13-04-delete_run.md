---
id: 13-04
title: "Delete the run end-to-end files"
packages: [tool/agentctl]
tdd: none
runner: human
decisions: [D3, D26]
read: []
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/chain/presentation/run test/orchestrator test/e2e"
commit: "test(agentctl): delete the run end-to-end files"
---
# 13-04 · Delete the run end-to-end files

Part of [[specs/agentctl_unit_tests/plan|plan]] · a [[specs/agentctl_unit_tests/notes/human_chain|human chain]] step ·
[[specs/agentctl_unit_tests/notes/unit_replacement|unit replacement]] · [[specs/agentctl_unit_tests/notes/e2e_layer|end-to-end layer]].

## Goal

The run end-to-end files are gone, and every case they held has a named replacement (A25).
After this step `test/e2e/` holds only the five smoke files.

## Do

- First `just step-deps TOPIC=agentctl_unit_tests STEP=13-04`.
- In `tool/agentctl/test/e2e/`, `git rm` chain_run_test.dart run/committer_test.dart run/dependencies_test.dart run/halt_reporter_test.dart run/preflight_test.dart run/run_support_test.dart run/wrap_up_test.dart.
- Check every row below: each replacement case exists under its step's test file
  (`grep -rF` the name). A missing one is a finding: add it by hand before deleting.
- Remove the `test/e2e/run/` directory, and any helper in
  `test/support/chain_run_harness.dart` no test uses any more (D26).
- `ls -R test/e2e` lists the five smoke files and nothing else.
- Paste the table below into the PR body, as the record A25 asks for.

## Don't

- Don't delete a smoke file (`test/e2e/*_test.dart` added in 12-03 and 12-04) or a unit test.
- Don't delete a file whose table has a row without a replacement.

## Replaces


### `test/e2e/chain_run_test.dart`

| End-to-end case | Replacement |
| --- | --- |
| self hosting end to end a self-hosted agent step on tool/agentctl goes red, green, polish and check and commits its tool/agentctl files (A1, A13) | smoke `test/e2e/self_hosted_step_test.dart` (12-04) |
| self hosting end to end a self-hosted run halts when an agent edits justfile (A8) | 09-02 "requireProtected asks for the protected changes with the run's selfHosting and returns when there are none (A17)" |
| self hosting end to end a self-hosted step whose agent changed an unlisted hook fails check (A14) | `test/check_gate_test.dart` "a tool/agentctl step under self hosting check fails a tool/agentctl step whose agent changed an unlisted config.yaml (A14)" |
| the green gate of a strict step (guard) still freezes the tests of its own packages | 06-06 "(guard) the green gate of a strict step reports a test change since red inside its packages in test_edits (A17)" |
| the green gate of a strict step ignores test changes outside its packages, such as a merge from dev | 06-06 "the green gate of a strict step ignores test changes since red outside its packages, such as a merge from dev (A17)" |

### `test/e2e/run/committer_test.dart`

| End-to-end case | Replacement |
| --- | --- |
| a clean run commits every phase boundary with trailers | 09-04 "commitPhase sends the override reason as the Override trailer, then clears it and current.json, refreshes the commits, pushes the branch and returns the sha (A17)" |
| the secret scan a finding that carries a secret is posted redacted and recorded | `test/secrets_test.dart` "RedactingGitHub redacts every write that carries text and records each" |
| the secret scan a secret an agent wrote into a test halts the phase commit without a report that carries it | 09-04 "a Halt from the commit propagates with current.json kept and nothing pushed (A17)" |

### `test/e2e/run/dependencies_test.dart`

| End-to-end case | Replacement |
| --- | --- |
| an agent that adds a git dependency halts before any gate | 06-02 "a pubspec with a git dependency throws the dependency halt before any gate runs (A14)"; 09-03 "dependencyHalt says a pubspec declares a dependency source agents may not add, one line per problem (A17)"; 09-03 "pubGet with a git dependency in packages/demo throws the dependency halt and runs no flutter pub get (A17)" |
| the SDK manifest a changed SDK stops preflight before pub get runs | 09-03 "resolve with an SDK change throws a Halt at where whose details list the changed file and say --force, and never resolves (A17)"; 11-04 "a Halt from resolving dependencies becomes a GateError of its reason and details (A17)" |
| the SDK manifest an SDK changed mid-run halts before the next pub get | 06-02 "stale dependencies are resolved for the key before the gate runs, so an SDK changed mid-run halts first (A14)"; 09-03 "resolve with an SDK change throws a Halt at where whose details list the changed file and say --force, and never resolves (A17)"; 09-03 "resolve with an unchanged SDK resolves once (A17)" |

### `test/e2e/run/halt_reporter_test.dart`

| End-to-end case | Replacement |
| --- | --- |
| an interrupt is recorded and leaves the in-progress record | 09-06 "recordInterrupt called twice writes one interrupted ledger row keyed by the current key and sets the status interrupted (A16)"; 10-04 "an Interrupted is rethrown and reports nothing, and run_end is recorded without an exit (A17)" |
| infrastructure failures GitHub unreachable while posting the review halts as infrastructure | 09-06 "infraHalt of a failed gh command is an infra Halt 'GitHub unreachable' whose details name the command, the retry window and the last error (A16)"; 09-07 "with a PR, reportHalt comments the report followed by the collapsed telemetry and syncs GitHub as halted at where (A16)"; 10-03 "an InfraFailure is reported as an infra halt and run returns 3 (A17)" |
| infrastructure failures a GateError before the PR exists still reaches the caller | 10-04 "a GateError thrown by preflight is rethrown and no halt is reported (A17)" |
| infrastructure failures a crash log that cannot be written still reports the crash | 09-06 "crashHalt whose log cannot be written still returns the infra halt, naming the path it could not write (A16)" |
| infrastructure failures a halt report survives GitHub being down | 09-07 "a comment that fails is logged, needs-sync is written, the status ends halted and reportHalt returns (A16)" |
| infrastructure failures a halt that a human must fix still clears the in-progress record | 09-07 "a halt a human must fix deletes current.json and saves the chain's halt record with the current key, where, reason, exhausted, overridable, the report and the halt state (A16)" |
| infrastructure failures a re-run after the outage finishes the chain unchanged | 09-07 "an infra halt keeps current.json and saves no halt record (A16)"; 11-01 "uncommitted changes with this chain's current.json go on and log the next unit as resuming its role and session (A17)" |
| infrastructure failures an agent that died after API calls resumes its session | 03-04 "an agent that died after API calls is resumed in its own session (A12)" |
| infrastructure failures an agent that died before any API call restarts in a new session | 03-04 "an agent that died before any API call is relaunched with the same prompt in a new session, not resumed, and the new session is what current.json holds (A12)" |
| infrastructure failures an error for a human mid-run is a halt too, not an infra one | 10-04 "a GateError after preflight is reported as a halt at where with its message, not infra, and run returns 1 (A17)" |
| infrastructure failures an infrastructure halt keeps the in-progress record | 09-07 "an infra halt keeps current.json and saves no halt record (A16)" |
| infrastructure failures an unexpected exception becomes a halt with a crash log | 09-06 "crashHalt writes the error and the stack to a crash log in the state dir and returns an infra Halt 'orchestrator error: StateError: boom' naming that file (A16)"; 10-03 "an unexpected error is reported as a crash halt and run returns 3 (A17)" |
| infrastructure failures display writes that fail never stop the run; the next sync fixes them | 08-05 "with no board syncGitHub still ticks the checklist and deletes needs-sync (A16)"; 08-05 "a failing PR edit is logged, writes needs-sync and does not throw (A16)"; 09-02 "display of a write that throws a GateError returns false, logs that it could not update, and writes needs-sync (A17)" |
| infrastructure failures flutter pub get is retried when pub.dev is unreachable | 09-03 "pubGet retries a flutter pub get that printed 'Network is unreachable' and returns after the second, successful run (A17)" |
| infrastructure failures only display writes run with the short budget | 07-05 "posting the review runs outside the display budget (A15)"; 09-02 "display runs the write inside the display budget and returns true, leaving needs-sync absent (A17)"; 10-01 "finishing syncs ready for review with the narrative, marks the PR ready outside the display budget and refreshes the feature PR inside it (A16)"; 11-04 "opening the PR runs outside the display budget and the label edit inside it (A17)" |
| infrastructure failures the new session of a restarted agent is what a crash resumes | 03-04 "an agent that died before any API call is relaunched with the same prompt in a new session, not resumed, and the new session is what current.json holds (A12)" |
| infrastructure failures the next run starts with a sync when the last one left work undone | 10-04 "with needs-sync present the run syncs GitHub as running after preflight and before the first step; without it, it does not (A17)" |
| infrastructure failures the preflight PR lookup failing is reported, not thrown | 09-06 "infraHalt of a failure that is not a gh command is 'network unreachable' (A16)"; 09-07 "with no PR, reportHalt makes no GitHub call and no sync (A16)"; 10-03 "an InfraFailure is reported as an infra halt and run returns 3 (A17)" |
| infrastructure failures three failed editPr calls leave the final body right | 08-05 "with no board syncGitHub still ticks the checklist and deletes needs-sync (A16)"; 08-05 "a failing PR edit is logged, writes needs-sync and does not throw (A16)"; 09-02 "display of a write that throws a GateError returns false, logs that it could not update, and writes needs-sync (A17)" |
| what a halt report carries a spent ladder reports what the last agent said | 04-05 "agentReport quotes the summary and notes under 'What the last agent reported' and is empty without them (A12)" |
| what a halt report carries two disputing agents in a row are quoted in the halt | 04-01 "a failure carrying agent_dispute moves the next attempt up a rung; a second dispute in a row halts 'two agents in a row dispute the gate', deferrable, without a diagnosis (A12)"; 04-05 "agentReport quotes the summary and notes under 'What the last agent reported' and is empty without them (A12)" |

### `test/e2e/run/preflight_test.dart`

| End-to-end case | Replacement |
| --- | --- |
| a format 3 plan whose chain 01 bumped the pubspec preflight accepts chain 01's version after chain 01 bumped the pubspec on the feature branch (A16) | `test/plan/presentation/plan_check_test.dart` "accepts chain 01's version after chain 01 bumped the pubspec on the feature branch (A16)" |
| a format 3 plan whose chain 01 bumped the pubspec preflight refuses a version that is not one step from the merge-base (A13, A16) | `test/plan/presentation/plan_check_test.dart` "reports a version that is not one step from the merge-base (A13, A16)", and 11-01 "a plan with a plan-check issue throws 'plan-check failed:' listing the issue indented, before any git call (A17)" |
| halt memory RETRY=1 after a spent ladder launches once, at the last rung | 04-03 "a retried unit whose halt was a spent ladder launches once, at the last rung, with no diagnosis and the work so far in its brief (A12)"; 11-02 "with retry, a matching halt sets retryUnit to its where and retryExhausted to its exhausted, and preflight deletes the record (A17)" |
| halt memory RETRY=1 after a spent ladder runs no agent when the gate passes now | 04-03 "a retried unit whose gate now passes returns rung 0 without launching (A12)" |
| halt memory RETRY=1 over a commit starts the ladder from rung 1 | 11-02 "with retry, a stale halt leaves retryUnit null (A17)" |
| halt memory RETRY=1 runs again, and clears the halt | 11-02 "with retry, a matching halt sets retryUnit to its where and retryExhausted to its exhausted, and preflight deletes the record (A17)" |
| halt memory a commit after the halt clears it and the gate runs | 04-03 "with gateFirst the gate runs before any agent and a pass returns rung 0 (A12)"; 11-02 "a halt record whose head no longer matches is stale: preflight goes on and deletes it (A17)" |
| halt memory a damaged halt file is set aside and the run goes on | 11-02 "a damaged halt record is set aside and preflight goes on, leaving chain 02's record alone (A17)" |
| halt memory a halt is remembered with what it was about | 09-07 "a halt a human must fix deletes current.json and saves the chain's halt record with the current key, where, reason, exhausted, overridable, the report and the halt state (A16)" |
| halt memory a halt of another chain is left alone | 11-02 "a damaged halt record is set aside and preflight goes on, leaving chain 02's record alone (A17)" |
| halt memory a halt that is not a spent ladder is not exhausted | 09-07 "a halt a human must fix deletes current.json and saves the chain's halt record with the current key, where, reason, exhausted, overridable, the report and the halt state (A16)" |
| halt memory a re-run with nothing changed stops at once, for free | 10-04 "HaltRepeated returns 1 and reports nothing (A17)"; 11-02 "a halt record matching HEAD, tree and step file logs its report, 'nothing changed since this halt' and RETRY=1 and throws HaltRepeated with no GitHub call, keeping the record (A17)" |
| halt memory an edit to a file the halt left dirty is a change | 09-05 "HaltState.read's tree changes when the uncommitted diff changes (A17)"; 11-02 "a stale halt with uncommitted changes and no current.json throws 'uncommitted changes' and keeps the record (A17)" |
| halt memory an infrastructure halt is not remembered | 09-07 "an infra halt keeps current.json and saves no halt record (A16)" |
| halt memory the unit is retried once: a second halt is a new ladder | 04-03 "the retry is taken once: retryUnit is cleared, so a second failure climbs a fresh ladder (A12)" |
| preflight asks GitHub for the chain PRs once | 11-03 "preflight asks GitHub for the chain PRs once and never for a single PR (A17)" |
| preflight names 01-01/red for a step that declares neither (A4) | 09-01 "nextUnit of a strict step that declares neither version: nor deps: is 01-01/red (A17)" |
| run-chain refuses a human chain before any branch, PR or commit (A7) | 11-01 "a chain whose steps are all runner: human throws 'chain 01 is run by hand — follow its step files' before any git or GitHub call (A17)" |
| stacked chains (guard) without the flag a HEAD tool/agentctl change in preflight still exits 75 (A28) | 11-04 "without self hosting, a different tool/agentctl tree after branch setup logs that agentctl changed and returns false before resolving or opening a PR (A17)" |
| stacked chains a restack that changes agentctl asks for a restart first | 10-03 "preflight returning false returns 75 and runs no step (A17)"; 11-04 "without self hosting, a different tool/agentctl tree after branch setup logs that agentctl changed and returns false before resolving or opening a PR (A17)" |
| stacked chains a resumed chain gets no merge into its own branch mid-run; its retarget still happens | 11-03 "a started chain behind its base only has its PR retargeted, logs that the next restack merges it, and merges nothing (A17)" |
| stacked chains chain 02 branches from chain 01's branch and its PR targets it while 01 is ready (A9) | 11-03 "chain 02 with chain 01's PR ready switches to feat-topic--02 from origin/feat-topic--01, opens its PR on feat-topic--01 and sets the stack line 'Stacked on chain 01 #1' (A17)" |
| stacked chains chain 02 preflight starts while the worktree is on chain 01's branch (A15) | 11-01 "on feat-topic--01 with a clean tree, chain 02's preflight goes on and switches to feat-topic--02 (A17)" |
| stacked chains chain 02 stops with chain 01's PR URL while 01 is a draft (A10) | 11-03 "chain 02 with chain 01's PR a draft throws naming that PR's URL before any switch or PR (A17)" |
| stacked chains preflight restacks before branching and never force-pushes (A14) | 11-04 "with no commits since the base, preflight commits 'chore(topic): start chain 01' with start trailers and a scope that allows nothing, then pushes the branch once without force (A17)" |
| stacked chains under the flag a HEAD-only tool/agentctl change in preflight does not restart (A9) | 11-04 "under self hosting, a merge-base equal to the trusted root's ref returns true and never compares the tree (A17)" |
| stacked chains under the flag preflight exits 75 when the merge-base moved away from the root ref (A9) | 11-04 "under self hosting, a merge-base with origin/dev other than the trusted root's ref logs that it moved and returns false (A17)" |
| the next unit of a format 3 plan whose 01-01 declares a version preflight names 01-01/deps as the next unit of a step that declares version: (A5) | 09-01 "nextUnit of a step that declares version: with no deps commit is 01-01/deps (A17)"; 11-05 "preflight logs the next unit and returns true (A17)" |
| the next unit of a format 3 plan whose 01-01 declares a version preflight names 01-01/red once the step's deps commit exists (A5) | 09-01 "nextUnit of that step once its deps commit of chain 01 exists is 01-01/red (A17)" |
| uncommitted changes without an interrupted phase stop preflight | 11-01 "uncommitted changes with no current.json of this chain throw 'uncommitted changes and no interrupted phase to resume' listing them (A17)" |

### `test/e2e/run/run_support_test.dart`

| End-to-end case | Replacement |
| --- | --- |
| protected paths a gate that modifies run.sh halts before the next gate | 06-02 "after each gate run requireProtected is asked for the key, so a gate that changed run.sh halts before the next (A14)"; 09-02 "requireProtected throws a Halt 'a protected path was modified' at the key, with the step, whose details list each change (A17)" |
| protected paths an agent that modifies the justfile halts | 03-04 "each launch sets the status to agent with chain, key and role, and asks requireProtected for the key and step after the run (A12)"; 09-02 "requireProtected throws a Halt 'a protected path was modified' at the key, with the step, whose details list each change (A17)" |
| the status file holds the current key during an agent run | 03-04 "each launch sets the status to agent with chain, key and role, and asks requireProtected for the key and step after the run (A12)" |
| the status file holds the gate being run | 06-02 "while a gate runs the status is gate with its key (A14)" |
| the status file says halted when the chain halts | 09-07 "a comment that fails is logged, needs-sync is written, the status ends halted and reportHalt returns (A16)" |
| the status file says sleeping, and until when, during a usage-limit sleep | 09-02 "sleep writes status sleeping with chain, key and the time it sleeps until, then sleeps that long on the clock (A17)" |

### `test/e2e/run/wrap_up_test.dart`

| End-to-end case | Replacement |
| --- | --- |
| run telemetry a commit-scope halt of a phase with no step names the phase | 09-05 "a commit with a change outside its scope and no step trailer halts at its phase with no step (A17)" |
| run telemetry a golden two snap commits touch is linked once | 07-01 "goldenLinks lists a golden image two snap commits touched once (A16)" |
| run telemetry a halt posts the launches and gates in a collapsed block of the comment | 09-07 "with a PR, reportHalt comments the report followed by the collapsed telemetry and syncs GitHub as halted at where (A16)" |
| run telemetry a halt writes the run note to the state dir, which no commit holds | 09-04 "a red phase commit with a pending golden image throws a Halt at the step naming the image and never commits (A17)"; 09-07 "reportHalt records a halt ledger row and writes the run note to the state dir (A16)"; 10-03 "run brackets the ledger with run_start and a run_end carrying the exit code (A17)" |
| run telemetry every run is bracketed by run_start and run_end | 10-03 "run brackets the ledger with run_start and a run_end carrying the exit code (A17)" |
| run telemetry the wrap-up note carries the launches, the gates and the run times | `test/run_notes_test.dart` "the chain note, from the whole ledger has one launch row per agent record, two sessions on one rung included", "the chain note, from the whole ledger tabulates every gate run, passes included", "the chain note, from the whole ledger puts run times in the frontmatter" |
| wrap-up commits the run notes, halts of earlier runs included | 10-01 "wrapUp without a wrapup commit writes the chain's run note, one note per failure and the ledger copy, then commits phase wrapup with a scope of requirements, lessons and runs only (A16)" |
