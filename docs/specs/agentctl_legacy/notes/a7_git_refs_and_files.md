---
tags:
  - spec-note
topic: agentctl_legacy
kind: behaviour
id: A7
---
# A7 · top level, files at a revision, merge base

Given a fixture repository with one commit holding `a.txt` = `hello\n` on branch `main`, when its
`GitRepository` is asked:

- `topLevel()` → `Right(<the fixture root>)`; over a directory that is not inside a repository →
  `Left`, a gate failure whose message is `not inside a git repository`.
- `showFile('HEAD', 'a.txt')` → `Right('hello\n')`; `showFile('HEAD', 'missing.txt')` → `Right(null)`.
- `mergeBase('HEAD', 'main')` → `Right(<HEAD's sha>)`; `mergeBase('HEAD', 'origin/nope')` → `Left`,
  a gate failure whose message holds git's output (it contains `origin/nope`).

## Decisions

D10.
