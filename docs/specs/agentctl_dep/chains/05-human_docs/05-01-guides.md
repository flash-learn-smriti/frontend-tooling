---
id: 05-01
title: "Guides and workflow docs: the plan owns dependencies and versions"
packages: [tool/agentctl]
tdd: none
runner: human
version: 0.80.0
decisions: [D2, D3, D5, D6, D12, D19]
read: []
verify:
  - just docs-check
  - just plan-check TOPIC=agentctl_dep
commit: "docs: dependencies and versions are the plan's"
---
# 05-01 · Guides and workflow docs

Part of [[specs/agentctl_dep/plan|plan]] · a [[specs/agentctl_dep/notes/human_chain|human chain]] step ·
[[specs/agentctl_dep/notes/deps_declaration|deps declaration]] ·
[[specs/agentctl_dep/notes/version_rules|version rules]] ·
[[specs/agentctl_dep/notes/versions_table|Versions table]] ·
[[specs/agentctl_dep/notes/deps_phase|deps phase]] ·
[[specs/agentctl_dep/notes/pubspec_guard|pubspec guard]].

## Goal

The guides describe format 3, `deps:`, `version:`, the Versions table, the deps phase and the
pubspec guard, and no longer tell anyone in a feature to bump by hand.

## Do

- First `dart run tool/agentctl/bin/agentctl.dart step-deps agentctl_dep 05-01`: it writes
  `tool/agentctl` `0.80.0` and commits it (A18).
- `docs/guides/planning.md`:
  - the step frontmatter example and bullets gain `version:` and `deps:`;
  - plan.md gains `## Versions`, and **format 3** replaces format 2 as what a new plan uses;
  - the chain-run table gains a `deps` row before red;
  - in **Rules every agent runs under**, the sandbox and **Version bumps** bullets say the plan
    owns both and the hooks deny pubspecs;
  - `files:` no longer mentions `pubspec.yaml`;
  - **Human chains** says to run `just step-deps` first in each step.
- `docs/guides/code_style.md#Versioning`: in a feature the planner picks patch, minor or major
  per package per chain (the Versions table) and the orchestrator writes it; a direct change
  outside the workflow still bumps by hand. `dependency_injection.md`: drop step 4 ("Bump the
  package version"). `testing.md`: `fuzz_support` comes from the step's `deps:` (`dev:fuzz_support`).
- `docs/workflow/workflow_enforcement.md`: the dependency paragraph (:65, :87) describes the
  deps phase, `step-deps`, the hook denials and the `check` halt.
  `docs/workflow/workflow_chain_run.md`: the deps phase, and Stage 2 no longer reviews version
  bumps. `docs/workflow/workflow_roles_and_models.md`: the implementer writes no `pubspec.yaml`.
- `docs/workflow/workflow_decisions.md`: a new W entry recording D2–D14, linking
  [[specs/agentctl_dep/plan|agentctl_dep]].

## Don't

- Don't edit the skill, plan-critic or the justfile here (05-02), or any `AGENTS.md` (05-03).
