---
tags:
  - spec-note
topic: agentctl_amend_spec
kind: decision
id: D23
---
# D23 · the barrel and the part library

The check gate holds neither of two files the plan can't usefully list: a `barrel.dart` in the directory of a `files:` entry (the bloc and cubit folder convention; 5 halts in October), and an import-only edit of a library whose `part` directives name a `files:` entry, in every `tdd` mode, since a part can't import. The library's own `part` directives decide, not the part's `part of`. (user)
