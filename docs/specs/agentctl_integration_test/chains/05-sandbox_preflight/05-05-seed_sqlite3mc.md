---
id: 05-05
title: The native-asset seed requires the locked sqlite3mc download
packages: [tool/agentctl]
tdd: strict
decisions: [D21, D22]
read: []
files:
  - tool/agentctl/lib/src/workspace/domain/native_assets.dart
stubs: |
  // lib/src/workspace/domain/native_assets.dart
  String? sqlite3mcDownload(FileStore files, String root) => throw UnimplementedError('tdd-stub');
tests:
  - file: tool/agentctl/test/workspace/domain/native_assets_test.dart
    cases:
      - "seeds nothing when the worktree holds the locked sqlite3mc download (A21)"
      - "copies the main checkout's cache when the worktree has only stale downloads (A21)"
      - "throws the seed GateError when no checkout holds the locked sqlite3mc download (A21)"
      - "keeps the any-download check when there is no package_config.json (A21)"
      - "sqlite3mcDownload names download-<first 8 hex> for any libsqlite3mc.x64.linux.so hash (property)"
      - "sqlite3mcDownload is null when asset_hashes.dart cannot be read (A21)"
passes_at_red:
  - "seeds nothing when the worktree holds the locked sqlite3mc download (A21)"
  - "keeps the any-download check when there is no package_config.json (A21)"
exemplar: tool/agentctl/test/chain/presentation/run/dependencies_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos lib && dart test test/workspace/domain/native_assets_test.dart test/chain/presentation/run/dependencies_test.dart test/gates/domain/deps_test.dart test/feature/presentation/lifecycle_test.dart test/chain/presentation/step_deps_test.dart test/chain/presentation/run/preflight_device_test.dart test/structure_test.dart"
forbid: ['\bprint\(', '\bFile\(', '\bDirectory\(']
commit: "fix(agentctl): seed only the locked sqlite3mc download"
---
# 05-05 · Seed sqlite3mc

Part of [[specs/agentctl_integration_test/plan|plan]] · [[specs/agentctl_integration_test/notes/sqlite3mc_download|sqlite3mc download]] · [[specs/agentctl_integration_test/notes/memory_file_store|MemoryFileStore]] ·
[[specs/agentctl_integration_test/notes/recording_shell|RecordingShell]] · [[specs/agentctl_integration_test/notes/gate_error|GateError]] · [[specs/agentctl_integration_test/notes/probe_findings|probe findings]].

## Goal

A worktree is seeded only with a cache that can build the locked sqlite3 offline
([[specs/agentctl_integration_test/notes/a21_seed_exact|A21]], [[specs/agentctl_integration_test/notes/d21_seed_exact_hash|D21]]).

## Do

- `native_assets.dart`: `sqlite3mcDownload` exactly as the sqlite3mc download note says, reading through `files.read`
  (absolute paths; `Uri.parse(rootUri).toFilePath()` for the package dir); the hash match is
  `RegExp(r"'libsqlite3mc\.x64\.linux\.so':\s*'([0-9a-f]{64})'")`.
- `seedNativeAssets` (signature unchanged): compute `sqlite3mcDownload(ws.files, ws.root)` once. With a path, return when
  `ws.files.exists(ws.abs(path))`, and pick as the source the first main checkout `root` with
  `ws.files.exists(p.join(root, path))`; with `null`, keep `_hasDownloads` for both. The `GateError` text and `_copy` stay.
- Tests: `Workspace('/w', shell, files: MemoryFileStore(...))` and a `GitRepository` over a `RecordingShell` as the
  exemplar builds them; answer `git` calls by their subcommand (the first arg after any `-c`/`--git-dir` prefixes, not a substring match —
  `config --get core.worktree` also contains `worktree`): `worktree` → `ProcResult(0, 'worktree /main\n', '')`,
  `rev-parse` → `ProcResult(0, '/main/.git\n', '')`, `config` → `ProcResult(1, '', '')`. Copy the exemplar's `GitRepository(ws, …)` construction; build `Workspace` directly.
- Fixture: `/w/.dart_tool/package_config.json` =
  `{"configVersion":2,"packages":[{"name":"sqlite3","rootUri":"file:///pc/hosted/pub.dev/sqlite3-3.9.1","packageUri":"lib/"}]}`;
  `/pc/hosted/pub.dev/sqlite3-3.9.1/lib/src/hook/asset_hashes.dart` holding the line
  `  'libsqlite3mc.x64.linux.so': '6739a37e<56 more hex>',` between two other entries. Stale download:
  `.dart_tool/hooks_runner/shared/sqlite3/build/download-b1772918/libsqlite3.so`; locked one:
  `…/download-6739a37e/libsqlite3mc.so`. Case 2 asserts `/w/…/download-6739a37e/libsqlite3mc.so` exists after seeding;
  case 4 writes no `package_config.json` at all (the shape of the existing seed tests) and only the stale download in `/w`.
- The property case is a plain `test` looping over 200 inputs from `Random(7)` (`dart:math`; agentctl has no `fuzzProperty`, its AGENTS.md rule 3) generating 64-char lowercase hex hashes,
  each written into the fixture's `asset_hashes.dart`; it asserts the returned path ends
  `download-${hash.substring(0, 8)}/libsqlite3mc.so`.

## Don't

- Don't change `seedNativeAssets`' signature or its callers (`deps.dart`, `feature_start.dart`, `preflight.dart`).
- Don't import or run the sqlite3 package's hook code, and don't hash the file's bytes; the directory name is the key.
- Don't edit the existing seed tests (the four named in the plan's facts and 05-03's `preflight_device_test.dart`); none
  writes a `package_config.json`, so the fallback keeps them passing.
