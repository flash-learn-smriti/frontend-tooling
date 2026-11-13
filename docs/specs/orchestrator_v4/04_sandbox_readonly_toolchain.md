---
tags:
  - spec
  - orchestrator-v4
topic: orchestrator_v4
area: security
priority: P0
depends_on:
  - 03_agents_offline_and_dependency_resolution
---
# 04. Sandboxed code cannot change the Flutter SDK or the pub cache

Read `README.md` in this folder first, then findings 3, 4 and 15 in
`docs/workflow/workflow_sandbox_findings.md`.

## What

- Gate sandbox: the SDK is mounted through a throw-away overlay and the pub cache read-only.
- Agent sandbox: the pub cache is read-only and only the SDK's lock and stamp files are
  writable.
- The orchestrator verifies the SDK's executables against a recorded manifest before it runs
  them unsandboxed.

## Why

Both sandboxes can write the whole SDK and `~/.pub-cache` (`SandboxLayout.writableCaches`, the
`--bind` lines of `run.sh`). Both are shared with everything outside:

- The orchestrator runs `flutter pub get` and `dart compile exe` from that SDK, unsandboxed.
  An agent's test that rewrites `bin/flutter` or `bin/cache/dart-sdk/bin/dart` gets code
  execution with the developer's full access at the next gate.
- The developer's own `flutter run` in any checkout compiles sources from `~/.pub-cache`. A
  package source file edited there is invisible in every PR diff.

After spec 03, agents no longer run `pub get`, so nothing sandboxed needs to write the cache.

## Probe first

1. `bwrap --overlay-src "$SDK" --tmp-overlay "$SDK"` works on this host (bubblewrap ≥ 0.11),
   and inside it `flutter test`, `dart analyze`, `dart format` and `just test` pass.
2. With `~/.pub-cache` bound `--ro-bind`, the same commands pass, and so does
   `dart run build_runner build` in one package.
3. In the Claude Code sandbox, a `denyWrite` path nested under an `allowWrite` path is honoured
   (finding 3 covered read over write, not this).
4. Find the smallest writable set under `$SDK/bin/cache` that lets `flutter test` and
   `dart analyze` run. Start from `allowWrite: ["$SDK/bin/cache"]` with `denyWrite` on
   `dart-sdk`, `artifacts`, `pkg`, `flutter_tools.snapshot` and `flutter_tools.stamp`, and
   record what is actually written (`find "$SDK" -newer <marker>` after a run).

Record all four as findings. If 1 fails on a host, that host cannot run gates: fail closed
with a `GateError` naming the bubblewrap version needed.

## How it works

### Gate sandbox (`run.sh`)

- Replace `--bind "$SDK" "$SDK"` with `--overlay-src "$SDK" --tmp-overlay "$SDK"`.
- Replace the `--bind` of `~/.pub-cache` with `--ro-bind`. `~/.dartServer`, `~/.dart-tool` and
  `~/.config/flutter` become `--tmpfs` (they are caches; nothing needs them to persist).
- `requireGateSandbox` runs `flutter --version` inside the sandbox, not `true`, so an overlay
  that mounts but breaks the SDK is caught at preflight.

### Agent sandbox (`agent_settings.dart`)

- `SandboxLayout.writableCaches` becomes: the paths probe 4 found, `~/.dartServer`,
  `~/.dart-tool`, `~/.config/flutter`.
- New `SandboxLayout.readOnlyToolchain`: `sdk`, `~/.pub-cache`. They go in `allowRead` and
  their sensitive children in `denyWrite` (`$SDK/bin/flutter`, `$SDK/bin/dart`,
  `$SDK/bin/internal`, `$SDK/packages`, `$SDK/bin/cache/dart-sdk`, `$SDK/bin/cache/artifacts`,
  `$SDK/bin/cache/pkg`, `$SDK/bin/cache/flutter_tools.snapshot`).
- Mind finding 3: an `allowRead` parent is mounted read-only over an `allowWrite` child. The
  writable SDK files must therefore be listed so that no read-allowed ancestor covers them, or
  the probe must show the nested form works. Follow the probe, not this sentence.

### SDK manifest

New `lib/src/orchestrator/sdk_manifest.dart`:

- `sdkManifest(sdk)`: SHA-256 of `bin/flutter`, `bin/dart`, every file under `bin/internal/`,
  `bin/cache/dart-sdk/bin/dart`, `bin/cache/dart-sdk/bin/dartaotruntime`, every file under
  `bin/cache/dart-sdk/bin/snapshots/`, and `bin/cache/flutter_tools.snapshot`.
- Stored at `<state base>/agentctl/sdk-manifest-<flutter version>.json` the first time a
  version is seen (trust on first use), written by `feature-start` and `runChainCommand`.
- `verifySdk()` recomputes and compares. Call it in `runChainCommand` before
  `compileAgentctl`, and in `ChainRun` before every `resolveDependencies`. A mismatch throws
  `Halt(key, 'the Flutter SDK changed since its manifest was recorded', details: <files>)`
  telling the operator to reinstall the SDK (`mise install flutter@<v> --force`) and delete the
  manifest.

## Tests

- `orchestrator_units_test.dart`:
  - `agentSettings` `allowWrite` contains neither the SDK root nor `~/.pub-cache`.
  - `run.sh` text contains `--tmp-overlay` for the SDK and `--ro-bind` for the pub cache, and
    no plain `--bind` of either.
- New `sdk_manifest_test.dart`: a manifest over a temp fake SDK; changing one byte of
  `bin/flutter` makes `verifySdk` report that file; a missing manifest is created, not an
  error.
- `run_chain_test.dart`: an injected failing `verifySdk` halts before `resolveDependencies`
  runs.
- Manual, recorded as a finding: inside the gate sandbox `echo x >> "$SDK/bin/flutter"`
  "succeeds" and the real file is unchanged afterwards; `echo x >> ~/.pub-cache/README.md`
  fails. Inside an agent's Bash both fail.

## Acceptance

- A full `just test` and `just lint` pass inside the new gate sandbox.
- One real agent run (any small step) completes with the new settings.
- The four probes and the manual check are findings.

## Do

- Keep `resolveFlutterSdk` and `flutterSdkProblem` as they are: the host still needs a
  writable `bin/cache` for the orchestrator's own calls.
- Hash with `package:crypto` if it is already a dependency of `tool/agentctl`; otherwise shell
  out to `sha256sum` rather than adding a dependency.
- Update rules 1 and the "Trust boundaries" diagram in `workflow_enforcement.md`, and W33.

## Don't

- Don't copy the SDK per worktree or per topic: a relocated SDK re-resolves its tool packages
  and the worktree's `package_config.json` points at the original path.
- Don't fall back to a writable bind when the overlay fails.
- Don't hash the whole SDK (2.3 GB); the listed executables are what the orchestrator runs.
- Don't make the worktree's `.dart_tool/` read-only.
