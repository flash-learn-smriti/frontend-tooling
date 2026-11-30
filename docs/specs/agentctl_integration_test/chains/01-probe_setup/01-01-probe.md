---
id: 01-01
title: Probe a real device run inside the gate sandbox
packages: [.]
tdd: none
runner: human
version: 0.9.5
decisions: [D4, D2, D13, D8]
read: []
verify:
  - just docs-check
commit: "docs(agentctl_integration_test): device run probe findings"
---
# 01-01 · Probe

Part of [[specs/agentctl_integration_test/plan|plan]] · a [[specs/agentctl_integration_test/notes/human_chain|human chain]] step ·
[[specs/agentctl_integration_test/notes/probe_findings|probe findings]].

## Goal

Answer P1–P7 of [[specs/agentctl_integration_test/notes/probe_findings|probe findings]] by hand before any agent step builds on them
([[specs/agentctl_integration_test/notes/d4_probe_and_smoke|D4]]).

## Do

- Scratch app, untracked and not a workspace member, inside the worktree (run.sh hides everything else; 06-02's
  `agentctl t` only maps `apps/*` and `packages/*`):
  `flutter create --offline --platforms linux apps/probe_app`; add `integration_test: {sdk: flutter}` and
  `sqlite3` (the workspace's constraint) to it, and `hooks: user_defines: sqlite3: source: sqlite3mc`; write
  `integration_test/smoke_test.dart` with two `testWidgets` (one passes, one fails on an `expect`) that pump the app
  and open an in-memory sqlite3 database. `flutter pub get` it outside the sandbox.
- Seed `apps/probe_app/.dart_tool/hooks_runner/shared/` from the main checkout's, as `seedNativeAssets` does.
- Install Xvfb by hand (`xorg-server-xvfb` on Arch), then in `apps/probe_app` run
  `AGENT_SDK=<flutter root> bash ../../tool/agentctl/sandbox/run.sh bash -c 'Xvfb :99 -screen 0 1920x1080x24 -nolisten tcp & for i in $(seq 100); do [ -S /tmp/.X11-unix/X99 ] && break; sleep 0.1; done; mkdir -m 700 -p /run/user/$(id -u); XDG_RUNTIME_DIR=/run/user/$(id -u) DISPLAY=:99 GDK_BACKEND=x11 NO_AT_BRIDGE=1 CI=false flutter test --no-pub -d linux --reporter json --timeout 5m integration_test/smoke_test.dart'`
  and answer P1–P5 (repeat P5 with the `linux-x64` engine artifacts moved aside).
- P6: from an agent session (`dart run tool/agentctl/bin/agentctl.dart sandbox-settings test-writer` settings), try `Xvfb :99`; record the error.
- P7: `cd apps/smriti && rm -rf build/linux && time flutter build linux --debug`, outside the sandbox.
- Fill the **Result** column of [[specs/agentctl_integration_test/notes/probe_findings|probe findings]]. For every "no", stop and re-plan the steps it names
  with `/plan-feature` before running chain 03. Delete `apps/probe_app/` when done.

## Don't

- Don't commit the scratch app or add `integration_test` to any workspace package (`integration_harness` 03-01 does).
- Don't change `run.sh` here; chain 05 does.
