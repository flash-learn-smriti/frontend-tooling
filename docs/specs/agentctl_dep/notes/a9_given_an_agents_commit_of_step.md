---
tags:
  - spec-note
topic: agentctl_dep
kind: behaviour
id: A9
---
# A9 · Given an agents' commit of step

Given an agents' commit of step 01-02 that changed `packages/demo/pubspec.yaml`, when
`check` runs, then it reports the file under `pubspec_edits` and the run halts with no fixer
and no override; the same change in a deps or a human commit is not reported, and neither is
`pubspec.lock`.
