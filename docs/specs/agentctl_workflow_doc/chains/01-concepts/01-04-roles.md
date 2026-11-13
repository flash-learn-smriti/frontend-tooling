---
id: 01-04
title: The roles note
packages: [tool/agentctl]
tdd: none
runner: human
decisions: [D1, D3, D9, D16, D17, D18]
read: []
verify:
  - 'test "$(grep -l -F "Lessons.capLessons" docs/guides/planning.md docs/workflow/*.md | grep -v -e workflow_decisions -e workflow_sandbox_findings)" = docs/workflow/workflow_roles_and_models.md'
  - '(for r in test-writer implementer lint-fixer fixer arbiter diagnostician plan-amender spec-reviewer quality-reviewer skeptic scribe lesson-scribe planner; do grep -qx "## $r" docs/workflow/workflow_roles_and_models.md || exit 1; done)'
  - '! grep -F "Stop hook: planned tests must pass" docs/workflow/*.md'
  - '! grep -F "never tests" docs/workflow/workflow_roles_and_models.md'
  - '! grep -F "Haiku scribe" docs/workflow/*.md'
  - '! grep -F "Opus review at chain end" docs/workflow/*.md'
  - just docs-check
  - just plan-check TOPIC=agentctl_workflow_doc
commit: "docs(workflow): the roles note names every role"
---
# 01-04 · Roles

Part of [[specs/agentctl_workflow_doc/plan|plan]] · a [[specs/agentctl_workflow_doc/notes/human_chain|human chain]] step · writes a [[specs/agentctl_workflow_doc/notes/concept_note|concept note]].

## Goal

`docs/workflow/workflow_roles_and_models.md` names every role `roles.dart` defines, with its
model, effort and what it may write, under its own heading.

## Do

- Rewrite *Roles* in `workflow_roles_and_models` in the concept-note shape. Keep a short
  overview table (role, model, effort), then one `## <role>` heading per role:
  `test-writer`, `implementer`, `lint-fixer`, `fixer`, `arbiter`, `diagnostician`,
  `plan-amender`, `spec-reviewer`, `quality-reviewer`, `skeptic`, `scribe`,
  `lesson-scribe`, `planner`. Each says what the role writes, when it runs (link
  `workflow_phases`) and its result schema. Add `prompts/_base.md` and
  `budgets.system_prompt`.
- Correct while rewriting (plan **Facts** → *Roles*): the three missing roles; `scribe` vs
  `lesson-scribe`; no Stop hook; the quality reviewer runs per batch; the test-writer's
  `dart_test.yaml`; read-only roles' limits. The implementer's tests rule links
  `[[workflow_tdd_modes#refactor]]`. **In the code** names `Lessons.capLessons`, the
  signature phrase.
- Update *Who runs where* to show every role.
- Replace with links: the role names in `workflow_phases`; the review stage models in
  `workflow_chain_run`; "Haiku scribe" in `workflow_reporting_and_docs`
  (its mermaid node becomes "Haiku lesson-scribe", with the link to
  `[[workflow_roles_and_models#lesson-scribe]]` in the prose beside it); the "Opus review at chain
  end" cell in `workflow_not_included` (Sonnet, with a link); and `workflow_enforcement`
  rule 8's per-role list ("`pre_edit.sh` enforces each role's writes" plus a link).

## Don't

- Don't name review or arbiter settings and symbols here. The fixer's review cap and the
  skeptic's batching are plain text ("see review", which 01-08 links), with no key names. Name
  the `Arbiter` and `PlanAmender` classes only, never their gate-dispute or limit symbols:
  01-06 and 01-07 own those.
- Don't touch *Escalation ladder* or its dispute paragraph: 01-05 and 01-06 move them out.
- Don't rename the file (D3): `workflow_terminology`, `workflow_chain_run` and
  `agentic_workflow` link it.
