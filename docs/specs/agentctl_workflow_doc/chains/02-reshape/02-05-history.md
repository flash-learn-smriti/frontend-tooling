---
id: 02-05
title: The history notes
packages: [tool/agentctl]
tdd: none
runner: human
decisions: [D5, D14, D16]
read: []
verify:
  - 'test "$(git show HEAD:docs/workflow/workflow_decisions.md | grep "^## W")" = "$(grep "^## W" docs/workflow/workflow_decisions.md)"'
  - '! git diff HEAD -U0 -- docs/workflow/workflow_decisions.md | grep "^-[^-]" | grep -v "^-\*"'
  - '! git diff HEAD -U0 -- docs/workflow/workflow_decisions.md | grep "^+[^+]" | grep -v "^+\*"'
  - 'git diff HEAD -U0 -- docs/workflow/workflow_decisions.md | grep -q "^+\*.*by \[\[workflow_self_hosting"'
  - 'grep -q "nestedUsernsBlocked" docs/workflow/workflow_sandbox_findings.md'
  - '! grep -F "probeNestedUserns" docs/workflow/workflow_sandbox_findings.md'
  - '! grep -F "## Verify before building" docs/workflow/workflow_sandbox_findings.md'
  - '! grep -F "## Verified agent sandbox baseline" docs/workflow/workflow_sandbox_findings.md'
  - 'grep -qx "## Findings that shape the design" docs/workflow/workflow_sandbox_findings.md'
  - '! grep -F "enabled only for roles that need it" docs/workflow/workflow_not_included.md'
  - just docs-check
  - just plan-check TOPIC=agentctl_workflow_doc
commit: "docs(workflow): mark superseded decisions, refresh the findings"
---
# 02-05 · History

Part of [[specs/agentctl_workflow_doc/plan|plan]] · a [[specs/agentctl_workflow_doc/notes/human_chain|human chain]] step.

## Goal

The history notes stay history: outdated decisions say what superseded them, and the findings
and the not-included list name nothing that is no longer true.

## Do

- `docs/workflow/workflow_decisions.md`: check each W entry against the concept notes, starting
  from the candidates in plan **Facts** → *Lifecycle* (W58 among them). For each one a note
  contradicts, change only its status line, in the file's own form:
  `*<source> · superseded by [[<note>#<heading>|<label>]] · <date>*`, or `revised by` when the old
  rule still holds in part (W58 stays true without self hosting, so it is revised). Skip an entry
  already marked (W26 is superseded by W57) (D5). Run `verify:` before committing: its checks
  diff against `HEAD`.
- `docs/workflow/workflow_sandbox_findings.md` (D14):
  - finding 29 names `ProcessControl.nestedUsernsBlocked()`;
  - finding 30 joins *Findings by theme*;
  - *Verified agent sandbox baseline* becomes one paragraph under a non-heading line, pointing
    at `agentctl sandbox-settings <role>` and `[[workflow_enforcement]]`;
  - delete *Verify before building*.
- `docs/workflow/workflow_not_included.md`: the *Adopted from community setups* line on the
  Dart and Flutter MCP server says no agent gets one (`--strict-mcp-config`; plan **Facts** →
  *Lifecycle*), linking `workflow_enforcement`.

## Don't

- Don't renumber, retitle or reword a W entry's body, and don't add a W number (D5).
- Don't rename *Findings that shape the design*: `agent_settings.dart` and `workflow_decisions`
  point at it.
