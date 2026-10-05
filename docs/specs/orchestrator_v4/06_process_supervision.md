---
tags:
  - spec
  - orchestrator-v4
topic: orchestrator_v4
area: brittleness
priority: P0
depends_on: []
---
# 06. Timeouts, one run at a time, clean interrupts and a heartbeat

Read `README.md` in this folder first, then `docs/workflow/workflow_resumability.md`.

## What

1. A watchdog that kills an agent or a gate that hangs.
2. A lock so two runs can never share a worktree or the machine.
3. Signal handling that kills child processes and leaves a resumable record.
4. A status file a human can read to see whether a run is alive.

## Why

- Nothing has a timeout. `IoShell.runWithEnv` uses `Process.run`; `ClaudeCli.run` reads stdout
  until it closes. Finding 8 already describes `flutter test` hanging while loading.
- Two chains each show about 10 hours with the label `agent:running`, no commit, and a recorded
  sleep that covers only part of it (PRs #235 and #237). Nobody could tell a sleep from a dead
  process.
- `ClaudeCli.run` calls `process.kill()` on the `claude` process only. Its Bash children (a
  test run inside the sandbox) keep running and keep the worktree and 15 GB of RAM busy.
- W42 says one chain at a time per machine. Nothing enforces it.

## How it works

### Config

`budgets:` in `tool/agentctl/config.yaml`, loaded by `Budgets.load`:

| Key | Default | Meaning |
| --- | --- | --- |
| `agent_idle_minutes` | 15 | no line on the agent's stream for this long: kill it |
| `agent_max_minutes` | 45 | wall clock of one launch |
| `step_gate_minutes` | 15 | `red`, `green`, `snap`, `polish`, `check`, `quick`, `t` |
| `workspace_gate_minutes` | 45 | `chain-gate`, `bench` |

### Process groups and kills

- `ClaudeCli.run` starts `setsid --wait claude …` so the agent and everything it spawns share
  one process group whose id is the child's pid.
- New `killGroup(pid)`: `kill -TERM -- -<pid>`, wait 5 s, `kill -KILL -- -<pid>`. Use it for the
  budget kill, the leak kill and the watchdog.
- Gates run through `run.sh`, whose bubblewrap uses `--unshare-pid` and `--die-with-parent`:
  killing the `bash` wrapper (TERM, then KILL) takes the whole sandbox down. Start gates with
  `Process.start` so there is a pid to kill.

### Watchdog

- `Shell.runWithEnv` gains an optional `Duration? timeout`. `IoShell` implements it with
  `Process.start` and a timer; on expiry it kills as above and returns `ProcResult(124, …)`
  with what was read so far. Update the fake shells in `tool/agentctl/test/` for the new
  parameter.
- `SandboxedGates.run` picks the timeout from the gate name. A timed-out gate goes down the
  existing "killed" path in `ChainRun._gateOnce` (one retry); a second timeout is
  `Halt('gate <name>', 'the gate timed out twice', …)`.
- `ClaudeCli.run` tracks the time of the last stdout line and the start time. On either limit
  it kills the group and returns `parser.outcome(code, killedFor: 'timeout')`.
- `ChainRun.runAgent` treats subtype `timeout` like `crash`, but the retry is a **fresh**
  session with the "earlier session was stopped; its changes are in the worktree" prefix (the
  same text the usage-limit path uses), never `--resume`. A hung session resumed hangs again.

### Locks

- `StatePaths.runLock` = `<state>/<topic>/run.lock`; `StatePaths.machineLock()` =
  `<state base>/agentctl/machine.lock`.
- `runChainCommand` opens both with `RandomAccessFile.lock(FileLock.exclusive)` (non-blocking)
  and holds them for the process lifetime. The OS releases them when the process dies, so
  there is no stale lock to clean up.
- Failure to lock: `GateError('another chain run holds <path> (pid <n>)')`, exit 2, before any
  GitHub call. Write the pid and start time into the file after locking.
- `restack`, `rollback` and `feature-finish` take the topic lock too.

### Signals

In `runChainCommand`: watch `ProcessSignal.sigint` and `sigterm`. On either: kill the current
child group, append `{kind: 'interrupted', key}` to the ledger, leave `current.json` in place,
exit 130. `ChainRun` exposes the running child through a small `Supervisor` object that
`ClaudeCli` and `SandboxedGates` register with.

### Heartbeat and `status`

- `StatePaths.status` = `<state>/<topic>/status.json`: `{pid, chain, key, role, model, since,
  last_event, state}` where `state` is `agent`, `gate`, `sleeping` (with `until`) or `github`.
  Written (atomically, tmp then rename) at each launch, each gate start, each sleep, and at
  most once every 30 s from the stream callback.
- New command `agentctl status <topic>` and recipe `just status TOPIC=<topic>`: prints the
  file, the age of `last_event`, and `DEAD` when `pid` is no longer running.
- `ChainRun.sleep` calls: write `sleeping until <time>` first, so a usage-limit wait is
  distinguishable from a hang.

## Tests

- `orchestrator_units_test.dart`: `IoShell` with a 1 s timeout on `sleep 30` returns 124 in
  under 10 s and no `sleep` process survives (`pgrep -f`).
- `run_chain_test.dart` (fakes):
  - a gate that returns 124 once is retried and the run continues; twice halts with
    "timed out twice";
  - an agent outcome with subtype `timeout` is followed by a launch with a **new** session id
    whose prompt starts with the "earlier session was stopped" text;
  - `status.json` holds the current key during an agent run and `sleeping` during a sleep.
- New `lock_test.dart`: a second `runChainCommand` against the same state dir fails with the
  "another chain run" error while the first holds the lock.
- `config_test.dart`: the four new keys load, default, and reject non-positive values.

## Acceptance

- Manual: start a chain on a scratch topic, `kill -TERM` the orchestrator during an agent run;
  `pgrep -f "claude -p"` and `pgrep bwrap` show nothing 10 s later; `just chain` again resumes.
- `just status` shows a live run, a sleeping run and a dead run correctly.

## Do

- Keep the usage-limit sleep exempt from every timeout.
- Record each watchdog kill in the ledger (`kind: 'watchdog'`, key, which limit).
- Document the new keys in `workflow_enforcement.md` rule 11 and the interruption table in
  `workflow_resumability.md`.

## Don't

- Don't `exec` bubblewrap from `run.sh` or remove its bash parent (finding 23).
- Don't implement the lock with a pid file and a liveness check; use the OS lock.
- Don't set an idle timeout below 10 minutes: a package's test run inside an agent's Bash is
  silent on the stream for minutes.
- Don't resume a timed-out session.
