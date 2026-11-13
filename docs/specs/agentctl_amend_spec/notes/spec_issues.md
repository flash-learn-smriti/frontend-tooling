---
tags:
  - spec-note
topic: agentctl_amend_spec
kind: component
---
# SpecIssues

The GitHub issues the green phase opens when the arbiter rules the spec wrong: the spec-defect issue of a halt, and the amended issue of an amendment.

Where it lives: `tool/agentctl/lib/src/chain/presentation/report/spec_issues.dart`, `SpecIssues` (`@LazySingleton(scope: 'run')`), with the templates `tool/agentctl/templates/spec-defect-issue.md` and `tool/agentctl/templates/spec-amendment-issue.md`.

## Facts

- `openSpecDefect` is today's `GreenPhase.openSpecDefect`, moved unchanged, then given `notAmended`.
- `openAmended` titles its issue `[<topic>] Spec amended in <id>: <title>`, labels it `spec-defect` and `amended`, ensures the `amended` label first and links it as a sub-issue of the feature issue when there is one.
- Its constructor takes `ctx`, `store`, `repo`, `github` and `reporter`, the three `GreenPhase` used for the issue.

## Decisions

D10, D11.
