---
tags:
  - spec-note
topic: agentctl_legacy
kind: component
---
# Layout rules

The structure checks this feature tightens; pure functions over path → source maps, applied to the
real tree by `tool/agentctl/test/structure_test.dart`.

Where they live: `tool/agentctl/lib/src/core/layout/` — `importIssues` and `placementIssues`
(`layout_rules.dart`), `constructionIssues` (`construction_rules.dart`), `directIoIssues`
(`direct_io_rules.dart`). Tests in `tool/agentctl/test/core/layout/`.

## Facts

- Imports (01-01): `core/di/` may import any area file; `core/cli/` may import an area's
  `domain/` only (`core/cli imports an area's non-domain file <target>`); every other `core/`
  file still reports `core imports area file <target>` (A3).
- Direct I/O (06-07): `Platform.environment` joins the patterns; `workspace/data/` stays exempt (A5).
- Construction (12-04): `constructedOnlyInData` gains `IoFileStore`, `SystemClock`,
  `IoProcessControl`, `IoLockStore`, `IoConfigFiles`, `IoHostEnvironment` (A4). The
  `lib/src/orchestrator/entry.dart` exemption goes in 20-02, once the file is gone.
- Placement (20-03): `legacyFolders` goes; a `.dart` file directly in `lib/src/` reports
  `<path>: not in core or an area`, and an unknown folder (`commands`, `orchestrator` included)
  `lib/src/<folder>: not core or an area` (A2).
- The existing cases these contradict are renamed or re-pointed in the same step (D6).

## Decisions

D5, D6, D9.
