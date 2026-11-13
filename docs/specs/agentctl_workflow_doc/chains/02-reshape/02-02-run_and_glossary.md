---
id: 02-02
title: The run's story and the glossary
packages: [tool/agentctl]
tdd: none
runner: human
decisions: [D2, D3, D16]
read: []
verify:
  - 'test "$(grep -n -m1 -F "**Restack**" docs/workflow/workflow_chain_run.md | cut -d: -f1)" -lt "$(grep -n -m1 -F "**Stack check.**" docs/workflow/workflow_chain_run.md | cut -d: -f1)"'
  - 'grep -q "refuses a chain whose steps are run by hand" docs/workflow/workflow_chain_run.md'
  - 'grep -q "Agent-Phase: polish" docs/workflow/workflow_terminology.md'
  - '! grep -F "only thing that decides a transition" docs/workflow/workflow_terminology.md'
  - '! grep -F "skeptic_batch" docs/workflow/workflow_chain_run.md'
  - just docs-check
  - just plan-check TOPIC=agentctl_workflow_doc
commit: "docs(workflow): the chain run as a story, terminology as a glossary"
---
# 02-02 · Run and glossary

Part of [[specs/agentctl_workflow_doc/plan|plan]] · a [[specs/agentctl_workflow_doc/notes/human_chain|human chain]] step.

## Goal

`workflow_chain_run` tells one run start to finish in links, and `workflow_terminology` is a
glossary: one line per term, each linking its owner.

## Do

- `docs/workflow/workflow_chain_run.md`: *Preflight* in the code's order (plan **Facts** →
  *Lifecycle*). Item 2 becomes the bold **Restack** and item 3 the bold **Stack check.**, and add
  the sentence "Preflight refuses a chain whose steps are run by hand." verbatim. The top flowchart shows each review
  stage as its own pipeline. *Per step* and *Chain gate, review and wrap-up* are a few sentences
  linking `workflow_phases`, `workflow_gates#chain gate`, `workflow_gates#bench` and
  `workflow_review`. The wrap-up list stays here, its facts checked against `WrapUp`.
- `docs/workflow/workflow_terminology.md`, *Terms*: one line per term plus a link to its owner
  heading. The **Gate** row's override exception links `[[workflow_resumability]]`. Add
  **Dispute**, **Amendment**, **Trusted root** and **Human chain** rows. The nesting diagram
  says "1..n" phases, not "3..5".
- The terminology worked example: add the `Agent-Phase: polish` commit before check, and
  name `deps` where the step would have one.

## Don't

- Don't restate any phase, gate, review or ladder rule in either note: link it (D2).
- Don't rename either note's headings: `workflow_resumability` and others link them.
