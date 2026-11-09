---
tags:
  - spec-note
topic: agentctl_constraints
kind: behaviour
id: A7
---
# A7 · step-deps reports a plan defect

Given human step 01-01 with `deps: {upgrade: ["collection:^1.19.0"]}` whose `pub add` prints `version solving failed`, when `stepDeps` runs, then the result is not ok, its summary is `plan defect: deps: of 01-01 do not resolve with the workspace`, its `data['tail']` contains `version solving failed (a plan defect, not an outage)`, the pubspec bytes are unchanged and HEAD has not moved.

Given a `pub add` failing with `Could not find package nope at https://pub.dev`, then the summary stays `deps: and version: of 01-01 could not be applied`.

Given the human step's `pub add` succeeds, then a commit with the `Agent-Phase: deps` trailer is made, as for `add:`.

## Decisions

D4.
