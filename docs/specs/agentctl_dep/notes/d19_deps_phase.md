---
tags:
  - spec-note
topic: agentctl_dep
kind: decision
id: D19
---
# D19 · Deps phase

`DepsPhase`, order 5, `appliesTo` = `declaresDeps`, done on a `deps` commit; commit subject `build(<scope>): <id> deps and version`; scope the step's packages' `pubspec.yaml` and `pubspec.lock`; `Dependencies.resolve` runs before the commit. *(planner)*
