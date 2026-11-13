---
tags:
  - spec-note
topic: edit_agentctl
kind: component
---
# Trusted root

A detached git worktree of the repository at `git merge-base HEAD origin/dev`, under the topic's
state dir (`<state>/agentctl/<topic>/trusted`). Under [[specs/edit_agentctl/notes/self_hosting|self hosting]]
it is the only source of agentctl a chain run executes or reads: the orchestrator process, the
gate binary, `sandbox/run.sh`, the hooks, `prompts/`, `templates/` and `config.yaml`. Nothing an
agent wrote reaches it until a human merged it into `dev`.

Where it lives: prepared by `tool/agentctl_trusted.sh` (protected, outside `tool/agentctl`),
which execs the binary it compiled there with `AGENT_TRUSTED_ROOT=<dir>`; verified and used by
`TrustedRoot` in `tool/agentctl/lib/src/orchestrator/trusted_root.dart`.

## Facts

- `TrustedRoot.resolve(ws, selfHosting, env)`: without the flag returns a root that reads the
  working tree exactly as today. With it, `AGENT_TRUSTED_ROOT` must name a clean directory whose
  `git rev-parse HEAD` equals the worktree's merge-base with `origin/dev`. Unset, or set while the
  committed flag is off → `GateError` before any git or GitHub call; at an older merge-base → exit 75
  so the launcher moves it.
- `TrustedRoot.read(rel)` returns a repository-relative file's text from the root.
- Readers it replaces under the flag: `snapshotTooling`, `compileAgentctl`, `config.yaml` loads
  (`entry.dart`, `agentctl.dart`, `planIssues`, `briefs.dart`), prompts, templates including
  `commit.md` (`repo.dart`), and the check gate's `forbid_global` (a copy in the read-only bin dir).
- Today: `snapshotTooling` reads `HEAD` (`entry.dart`), `compileAgentctl` the working tree,
  prompts (`roles.dart` `promptFile`, read in `run_chain.dart` per launch), templates
  (`templates.dart`) and `config.yaml` (`config.dart` `_configPath`, three loaders) the working tree.
- The restart check (`_agentctlCode` in `run_chain.dart`, exit 75) compares `HEAD`'s
  `tool/agentctl` tree before and after preflight; under the flag it compares the merge-base's.
- `just chain` and `just feature-run` re-run on exit 75; under the flag the re-run goes through
  the launcher again, which moves the root to the new merge-base.

## Decisions

D3, D4, D5, D6, D7, D29, D30, D31.
