---
tags:
  - spec-note
topic: agentctl_workflow_doc
kind: decision
id: D11
---
# D11 · The architecture note and AGENTS.md

`tool/agentctl/AGENTS.md` keeps every rule it holds (layout, import rules, line cap, errors, composition root, rules), because it loads automatically for self-hosting agents. It gains a "Read these when" table that names each concept note by repository path. `workflow_architecture` explains the shape without restating those rules, and links `tool/agentctl/AGENTS.md` by path for them:
- what each area does;
- how a chain run is put together;
- the `run` DI scope;
- how to add a command, phase, gate or role;
- the test pyramid.

It names symbols and area folders, not file paths. It replaces the *Implementation* table in `agentic_workflow`. (user: no objection)
