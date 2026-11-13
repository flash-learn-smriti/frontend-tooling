---
tags:
  - spec-note
topic: agentctl_dep
kind: rule
---
# version rules

Each package's version rises exactly one semver step per chain, set by the chain's first step
that names the package (format 3 only).

Where it lives: `isVersion`, `isNextCore`, `isNextBuild` in
`tool/agentctl/lib/src/plan/domain/version_steps.dart`; `stepVersionIssues(plan, baselines)` in
`tool/agentctl/lib/src/plan/domain/version_rules.dart`.

## Facts

- `isVersion(v, build: false)`: `^\d+\.\d+\.\d+$`; `build: true`: `^\d+\.\d+\.\d+\+\d+$`. No
  pre-release.
- `isNextCore(from, to)`: `to`'s `major.minor.patch` is `M.m.(p+1)`, `M.(m+1).0` or `(M+1).0.0`.
- `isNextBuild(from, to)`: both carry `+N` and `to`'s is `from`'s plus one, or neither carries one.
- The previous version of a package: its last `version:` in an earlier chain, else its
  [[specs/agentctl_dep/notes/package_baseline|PackageBaseline]] `version`. A package with no
  baseline and no earlier version only needs a well-formed version (either form).
- Steps are walked in plan order; a package's version is recorded even when it is wrong, so one
  mistake yields one issue.

## Messages (prefixed with the step's path)

- `version: chain <CC>'s first step on <pkg> must set its version`
- `version: <pkg>'s version is set by <CC-SS> in chain <CC>; drop it here`
- `version: "<v>" for <pkg> is not major.minor.patch` (`major.minor.patch+build` when the
  previous version has a build number)
- `version: <pkg> <to> is not one step from <from> (next patch, minor or major)`
- `version: <pkg> <to> must raise the build number of <from> by one`

## Decisions

D3, D4, D23, D24.
