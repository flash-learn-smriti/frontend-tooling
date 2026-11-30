---
tags:
  - spec-note
topic: agentctl_integration_test
kind: rule
---
# sqlite3mc download

The one native-asset file an offline build of the workspace needs from the sqlite3 build hook, because the root `pubspec.yaml` sets `hooks: user_defines: sqlite3: source: sqlite3mc`. Code: `tool/agentctl/lib/src/workspace/domain/native_assets.dart`.

- `String? sqlite3mcDownload(FileStore files, String root)` returns its root-relative path, or `null` when it can't be determined:
  1. read `<root>/.dart_tool/package_config.json` (`jsonDecode`), take the `packages` entry named `sqlite3`, and its `rootUri` as a path with `Uri.parse(rootUri).toFilePath()` — `null` when the file is missing, unreadable or not valid JSON, or has no such entry (never a throw);
  2. read `<that path>/lib/src/hook/asset_hashes.dart` and match `'libsqlite3mc.x64.linux.so': '<64 hex>'` — `null` when unreadable or unmatched;
  3. return `.dart_tool/hooks_runner/shared/sqlite3/build/download-<first 8 hex>/libsqlite3mc.so`.
- The hook names the download directory `download-<first 8 of the file's sha256>`, with the hash looked up by file name in that `asset_hashes.dart`; the key is content, not version, so a stale file never matches ([[specs/agentctl_integration_test/notes/probe_findings|P4]]).
- `seedNativeAssets(ws, git)` (signature unchanged): with a path, the worktree is seeded when it holds that file, and a main checkout qualifies as the source only when it holds the same relative file; with `null`, both checks stay today's any-`download-*` check. The copy itself is unchanged (`_copy`, every file but `.lock`).

## Decisions

[[specs/agentctl_integration_test/notes/d21_seed_exact_hash|D21]]
