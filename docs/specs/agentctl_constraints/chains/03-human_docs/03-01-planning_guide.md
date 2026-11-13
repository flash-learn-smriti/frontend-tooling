---
id: 03-01
title: "planning.md and the workflow docs describe upgrade:"
packages: [tool/agentctl]
tdd: none
runner: human
version: 0.92.1
decisions: [D18, D4]
read: []
verify:
  - "grep -q 'upgrade:' docs/guides/planning.md"
  - "! grep -Pzq 'changing an\\s+existing\\s+constraint' docs/guides/planning.md"
  - "grep -q 'plan defect' docs/workflow/workflow_chain_run.md"
  - "grep -q '^## W76' docs/workflow/workflow_decisions.md"
  - just docs-check
  - just plan-check TOPIC=agentctl_constraints
commit: "docs: planning.md and the workflow docs describe deps: upgrade:"
---
# 03-01 · The planning guide

Part of [[specs/agentctl_constraints/plan|plan]] · a [[specs/agentctl_constraints/notes/human_chain|human chain]] step · [[specs/agentctl_constraints/notes/upgrade_entry|upgrade entry]] · [[specs/agentctl_constraints/notes/plan_defect|plan defect]].

## Goal

The guides say how a plan changes an existing constraint and what an unresolvable step does.

## Do

- `docs/guides/planning.md`, step frontmatter example: add `upgrade: ["path:^1.9.0"]` under `deps:`.
- `planning.md#Dependencies and versions`, the `deps:` bullet: describe `upgrade:` (bare `name:constraint` of an existing pub.dev dependency, section kept, never with `add:`/`remove:` of the same name, compared semantically in plan order) and drop "changing an existing constraint is out of scope". The deps-phase bullet: `pub remove`, then one `pub add` with upgrades and adds; a version-solving failure halts as a plan defect naming the pinning pubspecs.
- `planning.md#A chain run`, the deps row: add "a version-solving failure halts as a plan defect".
- `docs/workflow/workflow_chain_run.md`, the deps row: upgrades in the one `pub add`; a solve failure is a plan defect with a conflict report, an exhausted outage the infra halt.
- `docs/workflow/workflow_decisions.md`: a new `## W76: A plan may change a constraint it owns` after W75, in its format — the `upgrade:` list, the semantic check, the plan-defect halt — linking [[specs/agentctl_constraints/plan|the plan]].

## Don't

- Don't edit older specs' notes (`agentctl_dep`, `agentctl_amend_spec`): they are history (D18).
- Don't describe a workspace-wide `pub upgrade`: it stays out of scope.
