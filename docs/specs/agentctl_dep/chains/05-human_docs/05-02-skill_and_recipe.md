---
id: 05-02
title: "plan-feature, plan-critic and just step-deps"
packages: [tool/agentctl]
tdd: none
runner: human
decisions: [D2, D3, D5, D6, D9, D17]
read: []
verify:
  - "just --list | grep -q step-deps"
  - just docs-check
  - just plan-check TOPIC=agentctl_dep
commit: "chore: plan-feature writes versions and deps; just step-deps"
---
# 05-02 · Skill, plan-critic, recipe

Part of [[specs/agentctl_dep/plan|plan]] · a [[specs/agentctl_dep/notes/human_chain|human chain]] step ·
[[specs/agentctl_dep/notes/step_deps|step-deps]] · [[specs/agentctl_dep/notes/format_3|format 3]].

## Goal

The planner writes format-3 plans with a Versions table, `version:` and `deps:`, the critic
checks them, and humans have a recipe for `step-deps`.

## Do

- `.claude/skills/plan-feature/SKILL.md`:
  - plans are `format: 3` and get a `## Versions` table (`| Package | From | To | Step |`), one
    row per package per chain, choosing patch, minor or major per `code_style.md#Versioning`;
  - the chain's first step on a package carries `version:`;
  - steps declare `deps:` (grammar per `planning.md`), including `dev:fuzz_support` for property
    cases in a package without it;
  - the **Do** bullet "the version bump" is gone, and the human-chain note runs `just step-deps`.
- `.claude/agents/plan-critic.md`: the bump check (:31) becomes "the Versions table agrees with
  `version:` and each step one semver step from the last; a dependency a test or **Do** needs is
  in `deps:`".
- `justfile`: a `step-deps` recipe after `rollback`, in its style: `TOPIC=` and `STEP=` from
  arguments or variables, the usage `just step-deps TOPIC=<name> STEP=<CC-SS>`, then
  `{{AGENTCTL}} step-deps "$topic" "$step"`.
- Root `AGENTS.md` **Commands**: a `just step-deps TOPIC=<topic> STEP=<CC-SS>` line ("a human
  step's deps: and version:, committed").

## Don't

- Don't change rule 6 of `AGENTS.md` here; 05-03 does.
