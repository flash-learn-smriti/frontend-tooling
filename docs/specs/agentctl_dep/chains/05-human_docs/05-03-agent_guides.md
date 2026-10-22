---
id: 05-03
title: "No guide tells an agent to bump a version"
packages: [tool/agentctl]
tdd: none
runner: human
decisions: [D15, D16]
read: []
verify:
  - "! grep -rn 'Bump .version:. in .pubspec.yaml.' packages/*/AGENTS.md apps/smriti/AGENTS.md"
  - just docs-check
  - just plan-check TOPIC=agentctl_dep
commit: "docs: package guides leave versions to the plan"
---
# 05-03 · Agent guides

Part of [[specs/agentctl_dep/plan|plan]] · a [[specs/agentctl_dep/notes/human_chain|human chain]] step.

## Goal

Every guide an agent loads agrees with the hooks: versions and dependencies are the plan's.

## Do

- Root `AGENTS.md` rule 6 (`CLAUDE.md` is a symlink): "**Versions are the plan's**: a feature's
  steps carry `version:` and `deps:` and the workflow writes them; a direct change outside the
  workflow bumps the package's `pubspec.yaml` by hand (`docs/guides/code_style.md#Versioning`)."
  `tool/agentctl/AGENTS.md` rule 4 says the same for this package.
- Delete the line "Bump `version:` in `pubspec.yaml`." (or its variant) from the `AGENTS.md` of
  `analytics`, `feature_backup`, `feature_card`, `feature_home`, `feature_profile`,
  `feature_search` (keep its README clause as its own bullet), `feature_settings`,
  `feature_stats`, `feature_study`, `feature_welcome`, `fuzz_support` and `test_support`.
- Reword the ones that carry guidance as advice to the planner: `design` (:93, minor for a new
  widget, major for a changed public API), `core` (:62, a changed export signature is major),
  `apps/smriti` (:91, a user-visible change raises the app's version and build number).
- `docs/lessons/planner.md`: delete the 2026-10-15 `[scope]` version-bump entry (D16).
- No package version changes for these guide-only edits (D15).

## Don't

- Don't touch `flash_card`'s schema-version or `feature_backup`'s manifest-version rules: they
  are not package versions.
