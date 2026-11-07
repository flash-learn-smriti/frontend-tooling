---
tags:
  - spec-note
topic: agentctl_legacy
kind: behaviour
id: A10
---
# A10 · error texts unchanged

Given each caller moved onto the [[specs/agentctl_legacy/notes/git_repository_interface|git methods]]
or onto the host environment, when its failure happens, then it raises today's text, as the
existing tests pin it:

- `inputHash` outside a repository: a `GateError` starting `git ls-files failed: `.
- `TrustedRoot.resolve` with no merge base: `no merge-base of HEAD with origin/dev:` and git's last
  five lines; a trusted root that is not a checkout:
  `AGENT_TRUSTED_ROOT <dir> is not a git checkout:`; a dirty one:
  `the trusted root <dir> is not clean:` and at most ten lines (D12: the dirty paths).
- `agentctl` outside a git checkout: the JSON error `not inside a git repository`, exit 2.
- `HOME` unset where a state path needs it: `HOME is not set`.

## Decisions

D10, D12, D22.
