---
id: 01-02
title: "feature-start --self-hosting"
packages: [tool/agentctl]
tdd: strict
runner: human
decisions: [D2]
read: ["tool/agentctl/lib/src/orchestrator/feature.dart", "tool/agentctl/lib/src/commands/spec_docs.dart"]
files:
  - tool/agentctl/lib/src/orchestrator/feature.dart
  - tool/agentctl/lib/agentctl.dart
  - justfile
tests:
  - file: tool/agentctl/test/lifecycle_test.dart
    cases:
      - "feature-start --self-hosting writes self_hosting: true into the new requirements frontmatter (A3)"
      - "feature-start without --self-hosting writes no self_hosting key (A3)"
      - "the self_hosting key is in the requirements commit feature-start makes (A3)"
passes_at_red: ["feature-start without --self-hosting writes no self_hosting key (A3)"]
verify: ["cd tool/agentctl && dart analyze --fatal-infos && dart test test/lifecycle_test.dart"]
forbid: []
commit: "feat(agentctl): feature-start --self-hosting"
---
# 01-02 · feature-start --self-hosting

Part of [[specs/edit_agentctl/plan|plan]] · [[specs/edit_agentctl/notes/self_hosting|self hosting]].

## Goal

A feature can be started [[specs/edit_agentctl/notes/self_hosting|self hosting]].

## Do

- `featureStart(…, {bool selfHosting = false})`: after `applyStartInfo`, before the requirements commit, `setFrontmatterValue(doc, 'self_hosting', 'true')` when set.
- `lib/agentctl.dart`: `feature-start` accepts `--self-hosting`; add it to `usage`.
- `justfile` `feature-start`: parse `SELF_HOSTING=1` like `FORCE` and pass `--self-hosting`.

## Don't

- Don't add `self_hosting` to `docs/_templates/spec_requirements.md`: absent means off (D2).
- Don't run agentctl codegen at feature-start: nothing asked for it, and `agentctl_foundation` commits generated files.
