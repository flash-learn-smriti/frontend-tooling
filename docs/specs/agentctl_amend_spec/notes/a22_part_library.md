---
tags:
  - spec-note
topic: agentctl_amend_spec
kind: behaviour
id: A22
---
# A22 · the library of a listed part

Given a strict step whose `files:` lists `user_part.dart`, a part of `user.dart`, when its agents change only the import directives of `user.dart`, then the check gate reports no `outside_files`. A body edit of `user.dart`, or an import-only edit of a library none of whose parts is listed, is reported as today.

## Decisions

D23.
