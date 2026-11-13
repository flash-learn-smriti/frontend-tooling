---
id: 03-04
title: "AgentLauncher: crashes, watchdog, status"
packages: [tool/agentctl]
tdd: characterize
decisions: [D2, D15, D16, D21]
read: []
files: []
tests:
  - file: tool/agentctl/test/chain/presentation/agents/agent_launcher_recovery_test.dart
    cases:
      - "an agent that died before any API call is relaunched with the same prompt in a new session, not resumed, and the new session is what current.json holds (A12)"
      - "an agent that died after API calls is resumed in its own session (A12)"
      - "a watchdog-killed agent restarts in a new session whose prompt says an earlier session was stopped, with one watchdog row and no sleep (A12)"
      - "an agent the watchdog kills on every launch is given up on after the per-call cap, never resumed (A12)"
      - "a launch for a step carries AGENT_TDD set to the step's tdd (A12)"
      - "each launch sets the status to agent with chain, key and role, and asks requireProtected for the key and step after the run (A12)"
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/chain/presentation/agents/agent_launcher_recovery_test.dart"
forbid: ['\bprint\(']
forbid_tests: ['chainFixture\(', 'chainRun\(', 'Fixture\.create\(', 'IoShell\(', 'Directory\.systemTemp', '\bProcess\.']
commit: "test(agentctl): unit tests for AgentLauncher's crash and watchdog recovery"
---
# 03-04 · AgentLauncher: recovery

Part of [[specs/agentctl_unit_tests/plan|plan]] · [[specs/agentctl_unit_tests/notes/run_unit|RunUnit harness]] ·
[[specs/agentctl_unit_tests/notes/unit_replacement|unit replacement]].

## Goal

How a launch recovers from a dead or hung agent, and what it tells the status file, is pinned on
`AgentLauncher.runAgent` (A12).

## Do

- New file beside 03-02's, same construction. A dead agent is an outcome the FakeRunner
  handler returns with `crash` set and `calls` 0 or > 0; a watchdog kill is the outcome the
  runner returns for a killed launch (find its shape in `agent_launcher.dart` and the
  end-to-end cases under **Replaces**).
- The status case reads the status file with `StatusFile.load(paths.status, files: u.files)`
  (not `StatusFile.read`, which reads the real disk) inside the handler, while the agent runs.
- `requireProtected` is the MockRunSupport method: verify it is called with the launch key and
  `step:` after the runner returned.
- The refactor case seeds a chain whose step has `tdd: refactor` (a `planStep(1, 1, 'demo',
  tdd: 'refactor')` plan) and reads the spec's env.
- Every case passes on today's code.

## Don't

- Don't change any `lib/` file; a case that fails is a finding to report.

## Replaces

- `test/e2e/run/halt_reporter_test.dart` "infrastructure failures an agent that died before any API call restarts in a new session", "infrastructure failures the new session of a restarted agent is what a crash resumes" → case 1
- `test/e2e/run/halt_reporter_test.dart` "infrastructure failures an agent that died after API calls resumes its session" → case 2
- `test/e2e/gates/gate_runner_test.dart` "the watchdog a timed-out agent is followed by a fresh session, never a resume" → case 3
- `test/e2e/gates/gate_runner_test.dart` "the watchdog an agent that times out again and again is given up on" → case 4
- `test/e2e/phases/step_pipeline_test.dart` "a refactor step every agent launch of a refactor step carries AGENT_TDD=refactor (A24)" → case 5
- `test/e2e/run/run_support_test.dart` "the status file holds the current key during an agent run", "protected paths an agent that modifies the justfile halts" → case 6 (and 09-02)
