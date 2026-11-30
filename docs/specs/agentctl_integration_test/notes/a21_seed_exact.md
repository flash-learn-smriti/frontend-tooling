---
tags:
  - spec-note
topic: agentctl_integration_test
kind: behaviour
id: A21
---
# A21 · The seed copies the locked sqlite3mc download

Given `.dart_tool/package_config.json` names `sqlite3` at `file:///pc/hosted/pub.dev/sqlite3-3.9.1` and `/pc/hosted/pub.dev/sqlite3-3.9.1/lib/src/hook/asset_hashes.dart` maps `'libsqlite3mc.x64.linux.so'` to a hash starting `6739a37e`:

- when the worktree holds `.dart_tool/hooks_runner/shared/sqlite3/build/download-6739a37e/libsqlite3mc.so`, seeding copies nothing;
- when the worktree holds only `download-b1772918/libsqlite3.so` and the main checkout `/main` holds the `download-6739a37e/libsqlite3mc.so`, seeding copies the main checkout's cache (that file included) into the worktree;
- when neither holds it — the main checkout only has stale downloads — seeding throws the existing `GateError` (`no native-asset cache to seed the sandbox from …`).

Given no `package_config.json` (or one that is unreadable, not JSON, or has no `sqlite3` entry), or an unreadable `asset_hashes.dart`, seeding behaves as before: any `download-*` directory counts.

## Decisions

[[specs/agentctl_integration_test/notes/d21_seed_exact_hash|D21]]
