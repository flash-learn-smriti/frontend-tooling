---
id: 05-01
title: run.sh provides XDG_RUNTIME_DIR
packages: [tool/agentctl]
tdd: strict
version: 0.99.0
decisions: [D12]
read: []
files:
  - tool/agentctl/sandbox/run.sh
tests:
  - file: tool/agentctl/test/gates/data/run_sh_env_test.dart
    cases:
      - "run.sh creates /run/user/<uid> with mode 0700 on its /run tmpfs (A16)"
      - "run.sh sets XDG_RUNTIME_DIR to /run/user/<uid> after --clearenv (A16)"
      - "run.sh still sets HOME and binds the worktree read-write (A16)"
passes_at_red: ["run.sh still sets HOME and binds the worktree read-write (A16)"]
verify:
  - "cd tool/agentctl && bash -n sandbox/run.sh && dart test test/gates/data/run_sh_env_test.dart test/orchestrator_units_test.dart"
forbid: ['Xvfb', '\bDISPLAY\b']
commit: "feat(agentctl): the gate sandbox has a runtime dir"
---
# 05-01 · run.sh env

Part of [[specs/agentctl_integration_test/plan|plan]].

## Goal

GTK finds a private `XDG_RUNTIME_DIR` in the gate sandbox ([[specs/agentctl_integration_test/notes/a16_sandbox_env|A16]], [[specs/agentctl_integration_test/notes/d12_runtime_dir|D12]]).

## Do

- `run.sh`: compute the uid once (`uid=$(id -u)`); after `--tmpfs /run`, add `--perms 0700 --dir "/run/user/$uid"`;
  after `--clearenv`, add `--setenv XDG_RUNTIME_DIR "/run/user/$uid"`.
- The test reads `sandbox/run.sh` as text the way `orchestrator_units_test.dart` does
  (`File('sandbox/run.sh').readAsStringSync()`) and asserts each added line and its order relative to `--tmpfs /run` and
  `--clearenv`; the guard case asserts `--setenv HOME "$HOME"` and `--bind "$WT" "$WT"`.

## Don't

- Don't start Xvfb or set `DISPLAY` in `run.sh` ([[specs/agentctl_integration_test/notes/d2_display_on_demand|D2]]).
- Don't unhide `/tmp/.X11-unix` or any host socket; the display lives on the sandbox's own `/tmp`.
