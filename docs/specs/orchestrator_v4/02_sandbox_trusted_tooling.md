---
tags:
  - spec
  - orchestrator-v4
topic: orchestrator_v4
area: security
priority: P0
depends_on: []
---
# 02. The orchestrator only executes tooling an agent could not have written

Read `README.md` in this folder first, then `docs/workflow/workflow_enforcement.md` and
`docs/workflow/workflow_sandbox_findings.md`.

## What

Close three ways agent-written code can run **outside** any sandbox:

1. Make the workflow's own files and the worktree's `.git` pointer read-only inside the gate
   sandbox.
2. Run the hooks and `run.sh` from a snapshot taken from the committed tree, outside the
   worktree.
3. Halt the moment a protected path differs from `HEAD`.

## Why

The gate sandbox (`tool/agentctl/sandbox/run.sh`) binds the whole worktree read-write. Gates
run agent-written tests. A test can therefore write to:

- `tool/agentctl/sandbox/run.sh`: the orchestrator runs it with `bash`, unsandboxed, at the
  next gate (`SandboxedGates.run`) and on every agent edit (`post_edit.sh`).
- `tool/agentctl/hooks/*.sh`: Claude Code runs hooks outside its sandbox.
- `tool/agentctl/lib/`: `compileAgentctl` compiles it and the orchestrator runs the result.
- `justfile`, `tool/agentctl/prompts/`, `templates/`.
- The worktree's `.git` **file**. It is a one-line pointer (`gitdir: …`). Repointed at a
  directory the agent controls, with a `config` that sets `core.fsmonitor` or `core.hooksPath`,
  the orchestrator's next `git status` runs the agent's program unsandboxed.

The agent sandbox already write-denies `protectedPaths` (`agent_settings.dart`). The gate
sandbox does not, and nothing protects `.git`. The commit-scope check in `Repo.commit` would
notice the change, but only at commit time, after the poisoned file has already run.

## How it works

### Read-only binds in `run.sh`

After `--bind "$WT" "$WT"`, add a `--ro-bind` over each path that exists:

`tool`, `.claude`, `.github`, `docs`, `justfile`, `CLAUDE.md`, `AGENTS.md`, `melos.yaml`,
`analysis_options.yaml`, `pubspec.yaml` (root) and `.git`.

`tool/agentctl` is a workspace member, so a workspace test run writes
`tool/agentctl/.dart_tool` and `tool/agentctl/build`. Both are git-ignored build output: bind
each read-write again **after** the `tool` ro-bind (create them first with `mkdir -p`).

Also hide other trees the gates never need: `--tmpfs /home` (before the binds that re-add the
worktree, the git dir, the SDK and the caches), `--tmpfs /mnt`, `--tmpfs /media`, `--tmpfs /srv`.
Order matters: every `--tmpfs` comes before every `--bind` that lives under it.

### Trusted snapshot

At the start of `runChainCommand` (`entry.dart`), before anything else runs:

- Write `git show HEAD:<path>` of `tool/agentctl/sandbox/run.sh` and every
  `tool/agentctl/hooks/*.sh` the new workflow uses (`session_start`, `pre_bash`, `pre_edit`,
  `post_edit`) into `StatePaths.toolingDir` (new: `<state>/tooling/`), mode `0755`.
- `agentSettings` takes the tooling dir and points every hook command at it.
- `SandboxedGates.run` and `requireGateSandbox` run `<tooling>/run.sh`.
- `post_edit.sh` calls `"$AGENT_TOOLING/run.sh"`; add `AGENT_TOOLING` to the `common` env in
  `runChainCommand`.

`HEAD` is trusted because only the orchestrator commits, and `CommitScope` never allows `tool/`.

### Protected-path check

New `Repo.protectedChanges()`: `git status --porcelain -z -- <protectedPaths> .git` as a list.
Call it:

- in `runChainCommand` before the snapshot and before `compileAgentctl`: non-empty throws
  `GateError('protected paths differ from HEAD: …')`;
- in `ChainRun` after every `runner.run` and every `gates.run`: non-empty throws
  `Halt(key, 'a protected path was modified', details: <the list>)`. Never auto-revert: a
  human needs to see it.

`protectedPaths` is the single source: a test asserts `run.sh`'s list matches it.

### Git that cannot be redirected

- In `runChainCommand`, read the worktree's `.git`. If it is a file, its `gitdir:` target must
  not be inside the worktree; otherwise `GateError`.
- Resolve the git dir and work tree once, there. Every orchestrator git call (`Git.out`,
  `Workspace.run('git', …)` in `repo.dart`, `stack.dart`, `feature.dart`, `native_assets.dart`)
  goes through one helper that passes `--git-dir=<resolved> --work-tree=<root>` and
  `-c core.fsmonitor=false -c core.hooksPath=/dev/null`.
- `agentSettings`: add `'$wt/.git'` to `denyWrite`, and `Edit`/`Write` deny rules for it.

## Tests

- `orchestrator_units_test.dart`:
  - `agentSettings` hook commands start with the tooling dir, not the worktree.
  - `denyWrite` contains `<wt>/.git`.
  - Every entry of `protectedPaths` appears in a `--ro-bind` line of `run.sh` (read the script
    as text).
- `run_chain_test.dart`:
  - A fake gate that leaves `tool/agentctl/sandbox/run.sh` modified halts with
    "a protected path was modified" before the next gate runs.
  - A fake agent that leaves `justfile` modified halts the same way.
- `workflow_git_test.dart`: with a `.git` file pointing inside the worktree, `runChainCommand`
  fails with the `GateError`; orchestrator git calls carry the `-c` overrides (assert through
  `_recording_shell.dart`).
- Manual check, recorded as a finding: inside `<tooling>/run.sh bash -c '…'`, each of
  `echo x >> tool/agentctl/sandbox/run.sh`, `echo x >> .git`, `echo x >> justfile`,
  `ls /home/*` fails or shows nothing, while `just test` and `just lint` still pass.

## Acceptance

- The manual check above passes on this machine and the result is a new finding in
  `workflow_sandbox_findings.md`.
- No orchestrator code path runs a script from inside the worktree: `grep -rn "tool/agentctl/sandbox/run.sh\|tool/agentctl/hooks" tool/agentctl/lib tool/agentctl/hooks`
  shows only the snapshot code.

## Do

- Keep `run.sh`'s single-threaded-bash parent and signal forwarding exactly as they are
  (finding 23).
- Keep the comment in `run.sh` that says which Dart constant its list mirrors.
- Update rule 1 and the trust-boundary diagram in `workflow_enforcement.md`.

## Don't

- Don't snapshot from the working tree. Use `git show HEAD:`.
- Don't make `.agent/`, `packages/` or `apps/` read-only: gates write reports and goldens.
- Don't revert a modified protected path automatically.
- Don't drop `--die-with-parent`, `--new-session` or any `--unshare-*` flag.
