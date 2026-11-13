---
tags:
  - spec-note
topic: edit_agentctl
kind: term
---
# Self hosting

A feature whose `requirements.md` frontmatter says `self_hosting: true`. Its agent steps may name
`packages: [tool/agentctl]` and change anything under `tool/agentctl/`; the rest of `tool/`,
`docs/`, `.claude/`, `justfile` and the workspace config stay protected. Absent or `false` means
off, and then nothing differs from before this feature (A28).

Where it lives: `Plan.selfHosting` (`tool/agentctl/lib/src/spec.dart`), read from the committed
requirements.md; written by `just feature-start TOPIC=<t> ISSUE=<n> SELF_HOSTING=1`.

## Facts

- Agents can never write requirements.md (`docs/` stays protected), so an agent cannot turn the flag on.
- Processes started by the orchestrator learn it from `AGENT_SELF_HOSTING=1` in their environment:
  the hooks (`pre_edit.sh`, `post_edit.sh`) and `sandbox/run.sh`.
- Every run reads the flag from `HEAD`'s requirements.md (`selfHostingAtHead`), like the launcher.
- A `tool/agentctl` step's `files:` names every hand-written non-test file it changes (lib, bin,
  prompts, templates, hooks, sandbox, `config.yaml`, `build.yaml`); `forbid:` applies to all of them.
- `tool/agentctl/analysis_options.yaml` stays protected under the flag.
- Under the flag the run executes only the [[specs/edit_agentctl/notes/trusted_root|trusted root]].
- What opens under the flag, for `tool/agentctl` only: the agent settings' write denies, the edit
  hook, the gate sandbox bind, `Repo.protectedChanges` and the startup check, the step's agent
  changes, the commit scope, the dependency hook and `pubspecProblems`.

## Decisions

D2, D3, D4, D8, D9, D10, D27, D28, D29, D30.
