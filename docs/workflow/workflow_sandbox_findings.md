---
title: Sandbox findings
aliases:
  - sandbox findings
tags:
  - workflow
  - sandbox
status: current
related:
  - "[[agentic_workflow]]"
  - "[[workflow_enforcement]]"
---
# Sandbox findings

Facts verified by probing the real Claude Code sandbox and by building the orchestrator. They explain the design in [[workflow_enforcement]] and are referenced by number (finding 10, finding 24 …) from the other workflow notes. Part of the [[agentic_workflow]].

## How the probes ran (verified 2026-09-28)

- **Setup:** `claude -p` on Haiku running scripted probes, Claude Code 2.1.283, Ubuntu 26.04, bubblewrap 0.11.1.
- **Method:** decoy secret files, so no real secret could leak into the output.
- **Baseline:** every probe was also run unsandboxed first, so a denial couldn't be mistaken for a probe that was broken anyway.

**What works inside the sandbox:**
- `just lint` (37 s) and the **full `just test`**: 22/22 packages in 258 s
- `flutter test`, `dart analyze`, `dart format`, `dart fix`
- `build_runner`, and `flutter pub get` while the network was allowed (it now runs outside, finding 16)
- `git status/log/diff`

**What the sandbox blocks:**
- reads of prod/staging env files and of anything outside the worktree
- writes outside the worktree
- git writes (the git dir is read-only)
- every network host (since [[workflow_decisions#W59: Agents have no network; the orchestrator resolves dependencies|W59]]; until then `pub.dev` and `storage.googleapis.com` were allowed)
- retrying a command unsandboxed (`allowUnsandboxedCommands: false`)

## Findings by theme

| Theme | Findings |
| --- | --- |
| Escaping the sandbox | 1, 2, 3, 14, 15, 25, 26, 28 |
| Secrets and env | 8, 9, 18 |
| Toolchain in a sandbox | 4, 5, 6, 7, 16, 17, 21, 23, 27 |
| Headless control and cost | 10, 11, 12, 13 |
| Machine setup | 19, 20, 22, 24, 29 |

## Findings that shape the design

1. **Ubuntu's AppArmor profile `bwrap-userns-restrict` breaks Claude Code's seccomp helper.** The error: `apply-seccomp: write /proc/self/setgroups … Permission denied`. The sandbox correctly **refuses to run** rather than falling back to unsandboxed. The seccomp filter only exists to block Unix sockets, so the workaround is `network.allowAllUnixSockets: true`.
2. **With all Unix sockets allowed, an agent can escape the sandbox.** Probed and confirmed:
   - your user D-Bus answered
   - `systemctl --user` worked, so `systemd-run --user` would start an unsandboxed process
   - the **SSH agent socket** was reachable

   Read-denying `/run/user/1000`, `/tmp/.X11-unix`, `/tmp/.ICE-unix` and `/run/dbus` closes every one of these (re-probed). These denies are **mandatory** while the AppArmor workaround is in place. The list is generated per host (`hostSocketCandidates`: also container engines, tmux, screen and `ssh-agent` directories), and the workaround is only switched on where `kernel.apparmor_restrict_unprivileged_userns` is 1 or a bubblewrap cannot start inside another (findings 24 and 29).
3. **An allowed ancestor path shadows a write hole.** An `allowRead` of a parent directory is mounted read-only *over* an `allowWrite` child. So write holes must never sit under a read-allowed directory.
4. **The Flutter SDK writes to its own `bin/cache` on every `flutter` or `dart` call.** The SDK directory therefore has to be writable; since [[workflow_decisions#W60: Sandboxed code cannot change the Flutter SDK or the pub cache|W60]] only that part of it is (finding 27). The orchestrator asks `flutter --version --machine` for its root, so a shim or wrapper on `PATH` can't mislead it, and refuses an SDK without a writable `bin/cache` (`AGENT_FLUTTER_SDK` overrides). mise's `flutter/latest` symlink isn't followed, so the orchestrator launches agents with the resolved SDK `bin` first on `PATH`.
5. **`just` writes temporary recipe scripts to `$XDG_RUNTIME_DIR/just`.** Agents are launched with `XDG_RUNTIME_DIR` unset, so `just` uses the sandbox temp dir instead.
6. **A read-denied home directory becomes an empty scratch mount.** Writes into it "succeed" but never reach the disk. That's safe, but it can mislead an agent.
7. **`git status` inside the sandbox shows placeholders** (`.bashrc`, `.bash_profile`, `.claude/commands`, …) that Claude Code mounts to protect shell config. They aren't on disk. Every brief tells the agent to ignore them (an `info/exclude` entry would be shared with the main checkout, where `.claude/commands` may be real).
8. **Denying reads of `env.g.dart` crashes the Dart compiler** (`FileSystemException … env.g.dart: Permission denied`), and `flutter test` then hangs while loading. Nearly every package depends on `core`, and the compiler runs inside the agent's sandbox. **Resolved (W21):** worktrees get a dummy `.env.dev` instead, so there's no secret to deny.
9. **`.env.dev` doesn't exist in the current checkout** (only `.env.example` does), and `.env.example` itself doesn't compile: its placeholders are `...`, including for `bool` and `int` fields, which envied rejects. The dummy is typed: invalid placeholders are dropped so `env.dart`'s defaults apply. build_runner caches envied's result without tracking the env file, so after changing a `.env.*` clear `packages/core/.dart_tool/build`.

### Found while building (verified 2026-09-28, Claude Code 2.1.283)

10. **A Stop hook can't hold an agent that returns structured output.** With `--json-schema`, Claude Code calls the Stop hook once, after the structured result, and ignores its block (without the schema, 8 consecutive blocks are honoured). The structured result is what makes statuses and disputes reliable, so the orchestrator does the keep-working loop itself by resuming the session ([[workflow_enforcement]] rule 9).
11. **Headless session control works.** `--session-id` then `--resume` in `-p` mode keeps the context; model, effort, settings and hooks come from the flags of each launch, so the orchestrator passes the same ones. SessionStart fires with `source: resume`. `dontAsk` gives no prompts; what it denies is listed in `permission_denials`.
12. **Usage limits are visible in the stream.** `--output-format stream-json` emits `rate_limit_event` with `status` (`allowed`/`rejected`), `resetsAt` (Unix seconds) and each window's utilization. The orchestrator sleeps until `resetsAt` plus 90 s, then resumes the session; a "hit your limit" result with no event sleeps 15 minutes and retries.
13. **Cost fields.** The result carries `usage` (`input_tokens`, `output_tokens`, `cache_read_input_tokens`, `cache_creation_input_tokens`), `total_cost_usd` (list price, notional on Max), `num_turns`, `duration_ms` and `modelUsage` per model. The budget counts all four token kinds.
14. **MCP servers run outside the sandbox.** The official Dart MCP server works and its tool schemas cost almost nothing (they load lazily), but its `lsp` and `analyze_files` tools could read paths the sandbox denies. Agents get no MCP server and no LSP plugin; the post-edit hook gives them diagnostics. `dart-lsp` stays for interactive sessions.
15. **Plain bubblewrap works where Claude Code's helper doesn't.** The AppArmor problem is the seccomp helper, not bubblewrap, so the gate sandbox can use `--unshare-net` (no network at all) with no socket workaround. The full `just lint` and `just test` pass inside it.
16. **`dart run` resolves dependencies online when `pubspec.lock` is newer than `.dart_tool/package_config.json`,** which fails with no network. Every version bump makes a pubspec newer (the live run's goal gate failed exactly this way), so before **each** gate the orchestrator runs `flutter pub get` outside the sandbox when any pubspec or the lock is newer than the package config, after checking the pubspecs ([[workflow_decisions#W59: Agents have no network; the orchestrator resolves dependencies|W59]]). pub get runs no package code. pub rewrites the lock on every get but the package config only when it changes, so after a successful get the orchestrator touches the package config; otherwise `dart run` keeps seeing a stale resolution.
17. **Codegen emits unformatted code** over the committed, formatted `*.module.dart` files, and a full `just codegen` takes about 14 minutes. `feature-start` runs `just format` after codegen and commits whatever still differs, so no agent's commit carries generator drift.
18. **`env.g.dart` is tracked in git** with the dev bake (an API URL; the PostHog key is empty). The committed values are visible to anyone with the repo, agents included, whatever the sandbox does. Consider untracking it (the `.gitignore` pattern `**/lib/config/env/env.g.dart` misses its real path, `lib/src/config/env/`).
19. **Project settings are untrusted in a new worktree:** `-p` ignores the project's `permissions.allow` until the directory is trusted interactively. The agent settings carry their own allowlist, so nothing depends on it; CLAUDE.md still loads.
20. **`smriti-mono` doesn't ignore `*-wk-*/` yet,** so a worktree shows as untracked there. `feature-start` warns until the line is added.
21. **`sqlite3`'s build hook downloads a prebuilt library** on the first build of any package that uses drift, which fails in both sandboxes (13 of 22 packages "failed to build"). The download lands in `.dart_tool/hooks_runner/shared/`, so `feature-start` and every preflight seed a worktree's cache by copying the main checkout's: a file copy, no network, no code run.
22. **`gh` isn't installed on this machine.** Every GitHub step needs it; the orchestrator stops at preflight with the install and `gh auth login` instructions. Sub-issues use the REST `sub_issues` endpoint; that call is unverified until `gh` is set up.
23. **`bwrap --die-with-parent` killed gates at random under the Dart orchestrator.** It is `PR_SET_PDEATHSIG`, which fires when the parent *thread* exits, and Dart launches processes from pool threads that retire: gates died with SIGKILL after 0–200 s, while the same gate run from a shell passed. `run.sh` no longer `exec`s bubblewrap; a single-threaded bash stays its parent and forwards interrupts. Separately, a workspace gate peaks around 15 GB of RAM (30 GB machine, no swap), so agents are told never to run `just test` or the workspace gates themselves, and one chain at a time is the limit on this machine. A gate killed by a signal is retried once.
24. **Arch (Omarchy) verified 2026-09-29** (Claude Code 2.1.283, bubblewrap 0.12.0, no AppArmor). Claude Code's seccomp helper works (`Seccomp: 2` inside an agent's Bash), so Unix sockets stay blocked and `allowAllUnixSockets` is off; `flutter test` passes in both sandboxes, drift packages included. The AUR `flutter-bin` package is unusable here: without the `flutter` group it runs the SDK from a FUSE unionfs under `~/.cache`. Use mise. Preflight now also requires `socat` (the agent sandbox needs it), `bash`, `git` and `just` installed system-wide (the sandboxes hide `$HOME`), and a gate sandbox that starts.
25. **The gate sandbox keeps the workflow's own files read-only (verified 2026-10-04,** Ubuntu 26.04, bubblewrap 0.11.1, [[workflow_decisions#W58: The orchestrator runs only tooling from HEAD|W58]]). Run from a `HEAD` copy of `run.sh` in a fresh linked worktree: `echo x >>` into `tool/agentctl/sandbox/run.sh`, `.git`, `justfile`, `docs/home.md`, `CLAUDE.md` and the root `pubspec.yaml` each failed with "Read-only file system", and so did creating a file under `tool/`; `packages/` and `tool/agentctl/.dart_tool` stayed writable and `git status` stayed clean. `ls -A /home/<user>` showed only the bind skeleton (the caches, `.local/share/mise` and the path to the worktree); the main checkout beside the worktree was gone, and `/mnt`, `/media` and `/srv` were empty. In the main checkout, `just lint` (34 s) and the full `just test` (24/24 packages, 8.5 min) passed inside it. The one failure on the way was finding 16 again (a pubspec newer than the package config), cleared the way the orchestrator clears it.
26. **The gate sandbox overlays the SDK and mounts the pub cache read-only (verified 2026-10-04,** Ubuntu 26.04, bubblewrap 0.11.1, [[workflow_decisions#W60: Sandboxed code cannot change the Flutter SDK or the pub cache|W60]]). `--overlay-src "$SDK" --tmp-overlay "$SDK"` needs bubblewrap 0.11 or newer and mounts the SDK as an overlay whose upper layer is a tmpfs. Inside it, `echo x >> "$SDK/bin/flutter"` succeeds and the real file's hash is unchanged afterwards; `echo x >> ~/.pub-cache/README.md` fails with "Read-only file system". In the main checkout the full `just lint` (69 s: `~/.dartServer` is now an empty tmpfs, so the analyzer starts cold; it was 34 s) and the full `just test` (24/24 packages, 6 min) pass inside it, and so do `flutter test --no-pub`, `dart analyze`, `dart format` and `dart run build_runner build` in one package. A bare `flutter test` (no `--no-pub`) reaches for pub.dev's advisories and fails offline, with the old writable bind as well; gates never run it.
27. **What `flutter` and `dart` write in the SDK.** After `flutter test --no-pub`, `dart analyze`, `dart format`, `flutter --version` and `dart --version`, `find "$SDK" -newer <marker>` lists only `bin/cache/` itself and five files in it: `lockfile`, `engine.stamp`, `engine.realm`, `libusbmuxd.stamp` and `libimobiledevice.stamp`. `bin/cache` itself changes, so files are created or replaced there, and the directory has to be writable, not just those files. Nothing under `~/.pub-cache` changes. The SDK is a git checkout (`$SDK/.git`) and the tool runs git in it (`bin/internal/update_engine_version.sh`), so its git dir is as sensitive as its executables.
28. **In the agent sandbox a `denyWrite` under an `allowWrite` holds, an `allowWrite` under an `allowRead` does not** (Claude Code 2.1.284, a Haiku agent running a probe script). With the SDK in `allowRead` and `bin/cache` in `allowWrite`, every write under the SDK failed, `engine.realm` included, and `flutter` failed with "Read-only file system": finding 3 still holds. With the SDK in `allowWrite` and its entries in `denyWrite` ([[workflow_decisions#W60: Sandboxed code cannot change the Flutter SDK or the pub cache|W60]]), appending to `bin/flutter`, `bin/dart`, `bin/internal/`, `.git/config`, `packages/`, `dev/`, `bin/cache/dart-sdk`, `artifacts`, `pkg`, `flutter_web_sdk`, `flutter_tools.snapshot`, `flutter_tools.stamp` and `flutter.version.json` was denied, and so was `echo x >>` into `bin/flutter` and into the pub cache, which stayed readable. The lock and stamp files of finding 27 stayed writable, and `flutter test --no-pub`, `dart analyze` and `dart format` passed. A *new* file at the SDK root or in `bin/cache` can still be created: nothing runs one.
29. **The AppArmor profile can bite while its sysctl reads 0 (seen 2026-10-04,** Ubuntu 26.04). `kernel.apparmor_restrict_unprivileged_userns` was 0, so finding 24's check left `allowAllUnixSockets` off, but the `bwrap-userns-restrict` profile was loaded and Claude Code's seccomp helper failed as in finding 1 (`apply-seccomp: write /proc/self/setgroups … Permission denied`), with the settings at `HEAD` too. Agents could not run Bash on this host until the workaround was set by hand; the probes for finding 28 ran with it. There the stale sysctl came from `/etc/sysctl.d/20-apparmor.conf`, left by the live ISO, and a user can't list loaded profiles. **Fixed (2026-10-07):** `probeNestedUserns` runs `bwrap` inside `bwrap`, which the profile blocks the way it blocks the helper. The workaround is on when the sysctl is 1 or the inner one fails while the outer one starts. On this host the probe reads blocked; on Arch both start, so the workaround stays off (finding 24).
30. **Self hosting opens only `tool/agentctl` in the gate sandbox (verified 2026-10-06,** Ubuntu 26.04, bubblewrap 0.11.1, `AGENT_SELF_HOSTING=1`). `run.sh` binds `tool/agentctl` read-write after the protected ro-binds and ro-binds its `analysis_options.yaml` on top. Inside it, `touch tool/agentctl/lib/x.dart` works, while `touch tool/agentctl/analysis_options.yaml`, `touch tool/check_import_boundaries.sh` and creating a file under `tool/` fail with "Read-only file system"; without the variable `tool/agentctl/lib` is read-only too. The full agentctl suite (`cd tool/agentctl && dart test`, 924 cases, 7 min 17 s) passes inside it with nothing changed in the test setup: no test needs a `HOME` write or a git identity from outside. The first two runs failed offline in `dart test`'s own `pub get` (finding 16: the lock was newer than `.dart_tool/package_config.json`); resolving outside the sandbox and touching the package config cleared it, as the orchestrator does before each gate.

## Verified agent sandbox baseline

In this, `<WT>` is the worktree and `<SDK>` is the resolved Flutter SDK (`~/.local/share/mise/installs/flutter/3.47.5`). Launch it as `env -u XDG_RUNTIME_DIR PATH=<SDK>/bin:$PATH claude -p --settings … --permission-mode dontAsk`.

```json
{
  "sandbox": {
    "enabled": true,
    "failIfUnavailable": true,
    "allowUnsandboxedCommands": false,
    "filesystem": {
      "denyRead": ["~/", "/run/user/1000", "/tmp/.X11-unix", "/tmp/.ICE-unix", "/run/dbus",
                   "<WT>/**/.env.prod", "<WT>/**/.env.staging"],
      "allowRead": ["<WT>", "<git dir of the worktree>", "~/.pub-cache"],
      "allowWrite": ["<SDK>", "~/.dartServer", "~/.dart-tool", "~/.config/flutter"],
      // Every SDK entry but bin/ and bin/cache/, plus bin/cache's executables (finding 28)
      "denyWrite": ["<SDK>/.git", "<SDK>/packages", "<SDK>/bin/flutter", "<SDK>/bin/internal",
                    "<SDK>/bin/cache/dart-sdk", "<SDK>/bin/cache/flutter_tools.snapshot", "…"]
    },
    "network": {
      "allowedDomains": [],
      "strictAllowlist": true,
      "allowAllUnixSockets": true   // only under Ubuntu's AppArmor restriction (findings 24, 29)
    }
  },
  "permissions": { "deny": ["Read(**/.env.prod)", "Read(**/.env.staging)"] }
}
```

The git-dir entry has to cover the worktree's own git directory **and** the shared object store. For a submodule worktree, that's `smriti-mono/.git/modules/frontend`, which contains `worktrees/<name>` (verified on a real linked worktree). The generated settings add a `denyWrite` for the workflow's own files and permission rules for the file tools; `agentctl sandbox-settings <role>` prints them.

## Verify before building

All checked; the results are findings 10–23 above, and 26–28 for [[workflow_decisions#W60: Sandboxed code cannot change the Flutter SDK or the pub cache|W60]]. Still open: the GitHub calls, which need `gh` (finding 22).
