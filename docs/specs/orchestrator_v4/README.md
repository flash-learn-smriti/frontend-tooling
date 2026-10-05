---
tags:
  - spec
  - orchestrator-v4
topic: orchestrator_v4
status: proposed
created: 2026-10-04
---
# Orchestrator v4: audit and improvement specs

An audit of the `agentctl` orchestrator (`tool/agentctl/`) against five goals: fewer tokens,
less waiting, better resumability, a tighter sandbox, and fewer failures. Each numbered file in
this folder is **one improvement, written to be implemented in one interactive session** by a
model that has not read the audit. Read this file first, then the one spec you were given.

## What the audit looked at

- The orchestrator source (`tool/agentctl/lib/`, `hooks/`, `sandbox/run.sh`, `prompts/`,
  `config.yaml`) and the design notes in `docs/workflow/`.
- 14 agent-run chains across four features: run notes under `docs/specs/*/runs/`, every chain
  PR's body, halt comments and label timeline, the commit trailers, and `docs/lessons/`.

## What the run data says

Totals over 14 chains: about 121M tokens, 34 halts, 25 human commits. Only 2 chains ran from
start to ready without a halt.

| Finding | Evidence | Spec |
| --- | --- | --- |
| Agent-written code can run outside the sandbox | Gates bind the whole worktree read-write, including `tool/agentctl/sandbox/run.sh`, the hooks and the worktree's `.git` pointer, which the orchestrator then executes or trusts unsandboxed | 02 |
| Agents can exfiltrate | Real `.env.dev` is readable through Bash; `storage.googleapis.com` is an allowed host; the orchestrator pushes whatever an agent writes | 03, 05 |
| The Flutter SDK and pub cache are writable from both sandboxes and shared with the developer's own builds | `SandboxLayout.writableCaches`, `run.sh` binds | 04 |
| No timeout anywhere | `IoShell` and `ClaudeCli.run` wait forever; two chains show about 10 h with the label `agent:running` and no commit | 06 |
| Any GitHub or network error crashes the run without a halt report | `runGh` has no retry; `ChainRun.run` only catches `Halt` | 07 |
| A halted chain re-run unchanged pays for the same failure again | Resumes that re-halted after 5 s to 3 min in five PRs; one re-climbed a five-rung ladder | 08 |
| 13 of 34 halts were the gate misreading correct work | Scope check tripped by a human's own fix, `forbid:` matched a test file, sandbox placeholders reported as out-of-scope files | 09 |
| The test-writer is the weakest link | 31.7 % of tokens; 22 of 49 implementer steps went to the arbiter and 21 rulings were "test wrong"; half of all lessons | 10, 11 |
| Lessons do not stop repeats and cost context every turn | `docs/lessons/test-writer.md` is about 4k tokens in every brief; the same five mistakes recur after being recorded | 11 |
| Ladders climb with no new information | One check loop failed 19 times through five rungs and a diagnosis (2.99M tokens) on a gate bug no agent could fix | 12 |
| The skeptic filters little | 46 findings, 4 refuted, 3.85M tokens | 13 |
| Review remediation is the main source of late halts | 12 of 34 halts; pins contradicting frozen tests; findings that ask to delete a test blocked by the drift gate | 14 |
| Workspace gates are a third of active time | Goal and chain gates: 257 of 785 active minutes; touched packages are tested twice (suite, then coverage) | 01, 15 |
| The per-turn context floor is paid on every turn of every agent | 11.1k tokens before the brief; `system_prompt: replace` was never probed | 16 |
| The record is too thin to tune from | Wall clock is "this run" only, no per-launch rows, no gate durations, no verdicts | 17 |

## The specs, in the order to implement them

| # | File | Goal it serves | Priority |
| --- | --- | --- | --- |
| 01 | `01_remove_legacy.md` | brittleness, speed | P0 (do first: every later spec assumes it) |
| 02 | `02_sandbox_trusted_tooling.md` | security | P0 |
| 03 | `03_agents_offline_and_dependency_resolution.md` | security | P0 |
| 04 | `04_sandbox_readonly_toolchain.md` | security | P0 (needs 03) |
| 05 | `05_secret_scan.md` | security | P1 |
| 06 | `06_process_supervision.md` | brittleness, resumability | P0 |
| 07 | `07_infra_retry_and_github_reconcile.md` | brittleness, resumability | P0 |
| 08 | `08_durable_state_and_halt_memory.md` | resumability, tokens | P0 |
| 09 | `09_gate_false_positives_and_override.md` | brittleness | P0 |
| 10 | `10_stricter_red_gate.md` | tokens, brittleness | P0 |
| 11 | `11_harness_kit_and_scoped_lessons.md` | tokens | P1 |
| 12 | `12_ladder_config_and_no_progress.md` | tokens | P1 |
| 13 | `13_review_batched_skeptic.md` | tokens, speed | P1 |
| 14 | `14_review_remediation_and_deferral.md` | brittleness, tokens | P0 |
| 15 | `15_workspace_gate_speed.md` | speed | P1 |
| 16 | `16_context_floor.md` | tokens | P1 |
| 17 | `17_run_telemetry.md` | tuning all of the above | P2 |

Specs are independent unless "Depends on" says otherwise.

## Decisions already taken with the owner (2026-10-04)

- **Threat model:** agent-written code is treated as potentially hostile. Close every path to
  unsandboxed execution and to exfiltration.
- **Agents stay serial.** No concurrent agents, reviewers included.
- **Legacy goes:** the old `/run-chain` workflow and format-1 plans (goals) are removed.
- **Review fixes never halt a chain:** a finding that can't be fixed at rung 2 is deferred to
  the human as an open PR comment and the chain finishes.
- **One skeptic per reviewer run**, not per finding.
- **Test-writer:** stricter red gate, a harness kit in the brief, and a start at rung 2.
- **Infrastructure failures** are retried for about 30 minutes, then halt.

## Decisions the specs make that the owner has not confirmed

Veto any of these before the spec is implemented; each spec marks them **(P)**.

- 14: correctness findings are fixed by one `fixer` run that must add a regression test,
  replacing the pin (test-writer) then fix (implementer) pair.
- 09: a human may override one named gate once (`OVERRIDE=`), recorded in a trailer and the PR.
- 10: two disputes per step are allowed before a halt (was one).
- 15: a package whose inputs are unchanged since it last passed is not re-tested at a re-run of
  the chain gate.
- 16: `Read` of a file already inlined in the brief is blocked by a hook.

## Rules for every spec

**Do**

- Work in the main checkout on a branch, never in a feature worktree: agents in a chain cannot
  write `tool/`, `.claude/` or `docs/`.
- Read `docs/guides/code_style.md` and `docs/guides/testing.md`
  before writing Dart, and the `docs/workflow/` note the spec names.
- Write or change the tests in `tool/agentctl/test/` first and watch them fail. The suite runs
  the orchestrator end to end against fake agents, gates and GitHub (`_fixture.dart`,
  `_fake_github.dart`, `_recording_shell.dart`): extend those fakes rather than adding new ones.
- Keep every new limit a key in `tool/agentctl/config.yaml` with a default in `Budgets`
  (`lib/src/config.dart`), validated like the existing keys.
- Finish with `just agentctl-test`, `just lint`, `just format` and `just docs-check` all clean.
- Update the `docs/workflow/` notes the change touches, and add one decision at the end of
  `docs/workflow/workflow_decisions.md` with the next free `W` number (source **U** for the
  decisions listed above as taken with the owner, **P** otherwise).
- Bump the version in `tool/agentctl/pubspec.yaml`.
- Where a spec says **probe first**, run the probe and record the result as a new numbered
  finding in `docs/workflow/workflow_sandbox_findings.md` before building on it.

**Don't**

- Don't let a model decide a transition. Every new rule is code with a test.
- Don't loosen a sandbox hole, permission rule or hook to make something pass. If a spec's
  design cannot work, stop and report it.
- Don't rename or drop existing `Agent-*` trailers or ledger keys: chains in flight and old
  history must still parse. Add keys instead.
- Don't run a real chain, call the real `gh`, or launch `claude -p` from a test.
- Don't batch several specs into one change.
- Don't quote `file:line` references or counts in docs; name the file and the symbol.
