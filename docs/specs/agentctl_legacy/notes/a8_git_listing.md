---
tags:
  - spec-note
topic: agentctl_legacy
kind: behaviour
id: A8
---
# A8 · listing files and commits

Given a fixture repository with `pkg/a.dart` committed, `pkg/b c.dart` untracked, `pkg/x.log`
ignored by `.gitignore` and `other/d.dart` committed, when its `GitRepository` is asked:

- `listFiles(['pkg'])` → `Right` holding `pkg/a.dart` and `pkg/b c.dart` (unquoted), neither
  `pkg/x.log` nor `other/d.dart`; `listFiles([])` holds every tracked and untracked, not ignored
  file. Outside a repository → `Left`, a gate failure whose message starts `git ls-files failed: `.
- `commitsOn('HEAD')` → `Right`, every commit reachable from `HEAD`, newest first, each with its
  sha, subject and `Agent-*` trailers as `parseLog` reads them; `commitsOn('nope')` → `Left`.

## Decisions

D10.
