---
id: 01-11
title: The self-hosting note
packages: [tool/agentctl]
tdd: none
runner: human
decisions: [D1, D2, D8, D10, D13, D16, D17, D18]
read: []
verify:
  - 'test "$(grep -l -F "merge-base HEAD origin/dev" docs/guides/planning.md docs/workflow/*.md | grep -v -e workflow_decisions -e workflow_sandbox_findings)" = docs/workflow/workflow_self_hosting.md'
  - 'test "$(grep -l -F AGENT_TRUSTED_ROOT docs/guides/planning.md docs/workflow/*.md | grep -v -e workflow_decisions -e workflow_sandbox_findings)" = docs/workflow/workflow_self_hosting.md'
  - 'grep -qx "## Coverage floor" docs/workflow/workflow_self_hosting.md'
  - 'grep -q "\[\[workflow_self_hosting#Coverage floor" docs/guides/testing.md'
  - 'grep -q "\[\[workflow_self_hosting" docs/guides/planning.md'
  - 'grep -q "\[\[workflow_self_hosting" docs/workflow/agentic_workflow.md'
  - '! grep -F "about 35" docs/guides/planning.md'
  - '! grep -F "no chain can write" docs/guides/planning.md'
  - '! grep -F "notes/trusted_root" docs/guides/planning.md'
  - '! grep -F "edit_agentctl/notes/self_hosting" docs/guides/planning.md'
  - just docs-check
  - just plan-check TOPIC=agentctl_workflow_doc
commit: "docs(workflow): one note for self hosting and the trusted root"
---
# 01-11 · Self hosting

Part of [[specs/agentctl_workflow_doc/plan|plan]] · a [[specs/agentctl_workflow_doc/notes/human_chain|human chain]] step · writes a [[specs/agentctl_workflow_doc/notes/concept_note|concept note]].

## Goal

`docs/workflow/workflow_self_hosting.md` says what the flag opens, where a self-hosted run's
tooling comes from and what the chain gate adds. `planning.md` keeps the planning rules only.

## Do

- Create `docs/workflow/workflow_self_hosting.md` in the concept-note shape, with
  `## The flag`, `## What opens`, `## Trusted root` (`merge-base HEAD origin/dev` and
  `AGENT_TRUSTED_ROOT` verbatim), `## Launcher and recipes`, `## Chain gate` and
  `## Coverage floor`.
- Move in `workflow_enforcement`'s two self-hosting paragraphs and fix its trust diagram's
  "tooling … from HEAD". Move in `planning.md` *Self hosting*'s trusted-root, chain-gate and
  coverage bullets. Correct while moving (plan **Facts** → *Self hosting*): only `chain` and
  `feature-run` re-run, and how; `feature-finish` goes through the launcher; drop the
  suite duration; `_namesNoTestFile`.
- `planning.md` *Self hosting* keeps: the flag line, `packages: [tool/agentctl]`, `files:`,
  `forbid:` and `verify:` rules, and a link. Delete its "first change … is a human chain"
  bullet. Swap its `edit_agentctl/notes/trusted_root` and `self_hosting` links for the note's
  headings.
- Turn the plain self-hosting mentions left by earlier steps into links: `workflow_gates`
  (chain gate), `workflow_enforcement` (protected paths), `feature_runbook` (step too big).
  `docs/guides/testing.md`: `[[planning#Self hosting]]` becomes
  `[[workflow_self_hosting#Coverage floor]]` (D13).
- Add a `workflow_self_hosting` row to `agentic_workflow`'s *Where to read next*.

## Don't

- Don't edit `docs/specs/edit_agentctl/notes/*` (D10). Link them under **Why**.
- Don't rename `planning.md`'s `## Self hosting` heading: the skill links it.
