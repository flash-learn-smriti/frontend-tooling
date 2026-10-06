---
id: 01-10
title: "gate sandbox binds agentctl; the suite inside it"
packages: [tool/agentctl]
tdd: strict
runner: human
decisions: [D8, D26, D27]
read: ["tool/agentctl/sandbox/run.sh", "docs/workflow/workflow_sandbox_findings.md"]
files:
  - tool/agentctl/sandbox/run.sh
tests:
  - file: tool/agentctl/test/orchestrator_units_test.dart
    cases:
      - "run.sh binds tool/agentctl read-write after the tool ro-bind when AGENT_SELF_HOSTING is 1 (A12)"
      - "run.sh ro-binds tool/agentctl/analysis_options.yaml after that read-write bind (A12)"
      - "run.sh passes AGENT_SELF_HOSTING through clearenv"
      - "(guard) run.sh has no read-write bind of tool/agentctl without the flag (A12, A28)"
passes_at_red: ["(guard) run.sh has no read-write bind of tool/agentctl without the flag (A12, A28)"]
verify: ["cd tool/agentctl && dart analyze --fatal-infos && dart test test/orchestrator_units_test.dart"]
forbid: []
commit: "feat(agentctl): gate sandbox writes tool/agentctl under self hosting"
---
# 01-10 · gate sandbox binds agentctl; the suite inside it

Part of [[specs/edit_agentctl/plan|plan]] · [[specs/edit_agentctl/notes/self_hosting|self hosting]].

## Goal

Gates of a [[specs/edit_agentctl/notes/self_hosting|self hosting]] run can format, fix, generate and test agentctl inside the sandbox, and the suite passes there.

## Do

- `run.sh`: when `AGENT_SELF_HOSTING=1`, `--bind "$WT/tool/agentctl" "$WT/tool/agentctl"` after the protected ro-binds, then `--ro-bind` its `analysis_options.yaml`; add the variable to the env passthrough. Update the header comment.
- Manual check (A12): inside `run.sh bash -c …` with the flag, `touch tool/agentctl/lib/x.dart` works, `touch tool/agentctl/analysis_options.yaml` and `touch tool/check_import_boundaries.sh` fail; `cd tool/agentctl && dart test` passes. Fix what the suite needs in its own setup (`GIT_AUTHOR_*`/`GIT_COMMITTER_*` in `test/_fixture.dart`, no `HOME` writes), never by widening the sandbox.
- Record the check as a finding in `docs/workflow/workflow_sandbox_findings.md`.

## Don't

- Don't bind `tool` read-write, or anything outside `tool/agentctl`.
- Don't give the sandbox network.
