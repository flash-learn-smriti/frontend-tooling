---
tags:
  - spec-note
topic: agentctl_dep
kind: decision
id: D21
---
# D21 · Layout

Entities, rules, the merge-base reader `package_baselines` and `planIssuesAtBase` (in `plan_rules.dart`) in `plan/domain/` (`dep_entry`, `package_deps`, `package_baseline`, `deps_rules`, `version_steps`, `version_rules`, `versions_table`, `dep_state_rules`, `format3_rules`), because `chain` and `feature` may import only `plan/domain`; the applier, phase, `stepDeps` and command in `chain/presentation/`. *(planner, plan-critic)*
