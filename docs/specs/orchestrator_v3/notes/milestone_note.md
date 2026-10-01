---
tags:
  - spec-note
topic: orchestrator_v3
kind: entity
---
# MilestoneNote

`docs/milestones/<slug>.md`, written by `/plan-milestone`, parsed by `MilestoneNote.parse(String path, String content)` in `tool/agentctl/lib/src/milestone.dart`. Committed straight to `dev` by `just publish-milestone`.

```yaml
---
tags: [milestone]
slug: app_settings
title: App settings
start: 2026-10-01
features:
  - topic: settings_import_export
    title: Import and export in settings
    issue: 163            # optional: adopt an existing issue
    priority: P1          # P0 | P1 | P2
    steps: [15, 25]       # rough range; the upper bound drives Size and Estimate
    depends_on: []        # topics in this note, or '#<n>' for an issue elsewhere
    brief: |
      One paragraph: what the feature does for the student and what it leaves out.
---
```

The body holds prose sections: `## Goal`, `## Features` (one `### <topic>` per feature; link its spec once one exists), `## Out of scope`, `## Open questions`.

- The parser rejects: missing `slug`/`title`/`start`, a feature without `topic`/`title`/`priority`/`steps`/`brief`, a bad priority, `steps` not `[min, max]` with `0 < min ≤ max`, a `depends_on` topic not in the note, and a dependency cycle (A22) — all before any GitHub call.
- Feature issue body = the brief, then the machine line `<!-- agentctl:estimate steps=<max> days=<days> -->` that `feature-start` reads back.
- Scheduling and sizes: [[specs/orchestrator_v3/notes/estimates|estimates]].
