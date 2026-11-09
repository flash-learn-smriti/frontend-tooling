---
tags:
  - spec-note
topic: agentctl_dep
kind: behaviour
id: A8
---
# A8 · Given any role

Given any role, when it runs `flutter` or `dart pub add|remove|get|upgrade|downgrade`,
then `pre_bash.sh` denies it with the same message; when an agent saves a pubspec,
`post_edit.sh` runs nothing, and a `.dart` edit is still analyzed.
