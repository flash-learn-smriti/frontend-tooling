---
tags:
  - spec-note
topic: edit_agentctl
kind: behaviour
id: A15
---
# A15 · Given the flag

Given the flag, when an agent saves `tool/agentctl/pubspec.yaml`, then the post-edit hook resolves it through `agentctl deps`; a `path:` dependency in it is a pubspec problem.
