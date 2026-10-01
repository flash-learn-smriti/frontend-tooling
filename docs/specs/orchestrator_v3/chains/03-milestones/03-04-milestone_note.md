---
id: 03-04
title: milestone note parser, cycles, sizes and schedule
goal: G6
packages: [tool/agentctl]
tdd: strict
runner: human
workspace_red_ok: false
decisions: [D17, D19, D21]
read: [tool/agentctl/lib/src/spec.dart]
stubs: |
  // tool/agentctl/lib/src/milestone.dart
  class MilestoneFeature {
    const MilestoneFeature({required this.topic, required this.title, this.issue, required this.priority,
      required this.minSteps, required this.maxSteps, this.dependsOn = const [], required this.brief});
    final String topic, title, priority, brief;
    final int? issue;
    final int minSteps, maxSteps;
    final List<String> dependsOn;   // topics in this note, or '#<n>'
  }
  class MilestoneNote {
    const MilestoneNote({required this.path, required this.slug, required this.title, required this.start, required this.features});
    final String path, slug, title;
    final DateTime start;
    final List<MilestoneFeature> features;
    static MilestoneNote parse(String path, String content);   // GateError listing every problem
  }
  class ScheduledFeature {
    const ScheduledFeature(this.feature, {required this.size, required this.days, required this.start, required this.target});
    final MilestoneFeature feature;
    final String size;
    final int days;
    final DateTime start, target;
  }
  String sizeFor(int maxSteps);
  int daysFor(int steps, int stepsPerDay);
  List<ScheduledFeature> schedule(MilestoneNote note, {required int stepsPerDay});
tests:
  - file: tool/agentctl/test/milestone_test.dart
    cases:
      - "parses slug, title, start and every feature field"
      - "rejects a dependency cycle (A22)"
      - "rejects a depends_on topic that is not in the note"
      - "rejects a priority outside P0 to P2 and steps that are not a min-max pair"
      - "sizes 15 to 25 steps as L and 3 days at 10 steps per day (A42)"
      - "sizeFor maps 5, 10, 20, 40 and 41 steps to XS, S, M, L and XL"
      - "schedules a dependent feature the day after its blocker ends (A43)"
      - "orders independent features by priority, then note order"
      - "a cross-milestone issue dependency does not move the schedule"
verify: ["just agentctl-test"]
forbid: []
commit: "feat(agentctl): parse and schedule milestone notes"
---
# 03-04 · Milestone note

Part of [[specs/orchestrator_v3/plan|plan]] · goal G6 · format in [[specs/orchestrator_v3/notes/milestone_note|MilestoneNote]], formulas in [[specs/orchestrator_v3/notes/estimates|estimates]].

## Goal

A milestone note is read, validated and turned into sizes and dates with no GitHub call, so every mistake surfaces before anything is created.

## Do

- `MilestoneNote.parse`: YAML frontmatter via `loadYaml` (as `Step.parse` does); collect **all** problems, then throw one `GateError('<path>: <problem>; <problem>')`.
- Validation per the [[specs/orchestrator_v3/notes/milestone_note|MilestoneNote]] note, including `tags` containing `milestone` and unique topics.
- Cycle detection over topic dependencies (ignore `'#<n>'` entries): name the cycle, e.g. `'dependency cycle: a → b → a'`.
- `sizeFor`: XS ≤ 5, S ≤ 10, M ≤ 20, L ≤ 40, else XL. `daysFor`: `(steps / stepsPerDay).ceil()`, minimum 1.
- `schedule`: Kahn's topological order; among ready features pick lowest priority number, then note order; each starts the day after the previous one's target (the first on `start`); `target = start + days - 1` (dates only, UTC midnight).

## Don't

- Don't read the board or GitHub here.
- Don't schedule features in parallel (out of scope).
