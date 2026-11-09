---
tags:
  - spec
topic: agentctl_linked_notes
status: In progress
created: 2026-10-29
issue: "[#265](https://github.com/Shakleen/smriti-frontend/issues/265)"
estimate_steps: 25
estimate_days: 3
self_hosting: true
planned_steps: 12
planned_days: 2
---
# Agentctl linked notes

| | |
| --- | --- |
| **Status** | In progress |
| **Created** | 2026-10-29 |
| **Last updated** | 2026-10-30 |
| **Owner** | Shakleen Ishfar |
| **App version** | 0.5.10+0 |
| **Target version** | _TBD_ |
| **GitHub issue** | [#265](https://github.com/Shakleen/smriti-frontend/issues/265) |
| **Milestone** | [Orchestrator v5: maintainable agentctl](https://github.com/flash-learn-smriti/smriti-frontend/milestone/3) |
| **Branch** | `feat-agentctl_linked_notes` |
| **PR** | _none yet_ |
| **Plan** | `plan.md` in this folder — written by `/plan-feature agentctl_linked_notes` |

## Progress

<!-- Maintained by `just progress TOPIC=agentctl_linked_notes` and the chain wrap-up, which also set the `status`
     property. Don't edit by hand. -->
<!-- progress:start -->
| Chain | What | Status | Steps | Updated |
| --- | --- | --- | --- | --- |
| 01 | Note rules | Done | 7 | — |
| 02 | Briefs | Ready for review | 5 | 2026-10-30 |
| 03 | Human docs | Pending | 3 | — |
<!-- progress:end -->


## Overview

Today behaviours (`A1`) and decisions (`D2`) are written in `requirements.md` and `plan.md` and
their text is copied into step files and briefs. This extends the existing spec notes
(`docs/specs/<topic>/notes/`, kinds entity, component, rule and term, already inlined into
briefs) with two kinds, [[specs/agentctl_linked_notes/notes/behaviour_note|behaviour]] and
[[specs/agentctl_linked_notes/notes/decision_note|decision]], each a note carrying `id: A1` or
`id: D2` in its frontmatter and referenced everywhere else by wikilink only. A step's
`decisions: [D22]` keeps its ids but `plan-check` resolves them to notes instead of table rows;
`plan.md`'s Decisions section becomes a list of links, and the acceptance examples in
`requirements.md` the same. `plan-check` rejects a dangling id or link, and rejects copied text:
any line of a note's body of 40 or more characters that appears verbatim in `requirements.md`,
`plan.md` or a step file ([[specs/agentctl_linked_notes/notes/copied_line|copied line]]). The
brief builder resolves the linked notes and inlines their text as it does today, so an agent
still gets everything in one read.

The switch is [[specs/agentctl_linked_notes/notes/format_4|format 4]] in `plan.md`'s
frontmatter: a format-4 spec keeps every format-3 rule and adds the note rules, and today's
`plan-check` already accepts a higher format number, so nothing in flight is disturbed. Three
chains: 01 and 02 are agent chains on `tool/agentctl` (the rules, then the briefs), and 03 is a
[[specs/agentctl_linked_notes/notes/human_chain|human chain]] for the protected files — the
behaviour and decision templates under `docs/_templates/`, `docs/guides/planning.md` and the
`/plan-feature` skill and `plan-critic` agent under `.claude/`. The human chain runs last, so
the skill never promises a format the installed gates still reject.

Existing finished specs are left as they are; the old format keeps working for in-flight
features (`custom_themes`). Leaves out rewriting the workflow docs and migrating any existing
spec.

## Functional requirements

1. A spec note's `kind:` is one of entity, component, rule, term, behaviour or decision. A
   behaviour note carries `id: A<n>` and a decision note `id: D<n>`; no other kind carries an
   `id:`, and no two notes of a spec share one.
2. In a format-4 spec, `plan.md`'s `## Decisions` and `requirements.md`'s `## Acceptance
   examples` hold links to those notes, and the old inline forms there are rejected.
3. A step still names its decisions in `decisions:` and still cites `(A3)` in a test case name;
   `plan-check` resolves both against the spec's notes.
4. `plan-check` reports a note link of the spec that resolves to no file, and a behaviour or
   decision note that nothing links.
5. `plan-check` reports a line of a note's prose, 40 characters or more, copied verbatim into
   `requirements.md`, `plan.md` or a step body.
6. Every brief that carries decisions and acceptance examples today carries the notes' bodies
   instead when the spec is format 4, each note once; so do the chain's GitHub sub-issue and the
   spec-reviewer's pointer to the spec.
7. A format-3 spec behaves exactly as it does today.
8. The templates, `docs/guides/planning.md`, the `/plan-feature` skill and the `plan-critic`
   agent describe format 4.

## Acceptance examples

- [[specs/agentctl_linked_notes/notes/a1_given_a_note_file_whose_frontmatter|A1 — Given a note file whose frontmatter]]
- [[specs/agentctl_linked_notes/notes/a2_given_a_spec_whose_notes_folder|A2 — Given a spec whose notes/ folder]]
- [[specs/agentctl_linked_notes/notes/a3_given_a_spec|A3 — Given a spec]]
- [[specs/agentctl_linked_notes/notes/a4_given_a_note_whose_kind_is|A4 — Given a note whose kind: is]]
- [[specs/agentctl_linked_notes/notes/a5_given_a_behaviour_note_with_no|A5 — Given a behaviour note with no]]
- [[specs/agentctl_linked_notes/notes/a6_given_two_notes_of_the_spec|A6 — Given two notes of the spec]]
- [[specs/agentctl_linked_notes/notes/a7_given_a_format_4_spec|A7 — Given a format-4 spec]]
- [[specs/agentctl_linked_notes/notes/a8_given_a_format_4_spec_whose|A8 — Given a format-4 spec whose step]]
- [[specs/agentctl_linked_notes/notes/a9_given_a_format_4_spec_with|A9 — Given a format-4 spec with specs/topic/notes/missing]]
- [[specs/agentctl_linked_notes/notes/a10_given_a_format_4_spec_with|A10 — Given a format-4 spec with a]]
- [[specs/agentctl_linked_notes/notes/a11_given_a_note_whose_prose_holds|A11 — Given a note whose prose holds]]
- [[specs/agentctl_linked_notes/notes/a12_given_a_format_4_spec|A12 — Given a format-4 spec]]
- [[specs/agentctl_linked_notes/notes/a13_given_a_format_3_spec_with|A13 — Given a format-3 spec with a]]
- [[specs/agentctl_linked_notes/notes/a14_given_a_format_4_spec_whose|A14 — Given a format-4 spec whose step]]
- [[specs/agentctl_linked_notes/notes/a15_given_a_format_4_spec_whose|A15 — Given a format-4 spec whose step]]
- [[specs/agentctl_linked_notes/notes/a16_given_a_format_4_step_that|A16 — Given a format-4 step that both]]
- [[specs/agentctl_linked_notes/notes/a17_given_a_format_3_spec|A17 — Given a format-3 spec]]
- [[specs/agentctl_linked_notes/notes/a18_given_a_format_4_spec|A18 — Given a format-4 spec]]
- [[specs/agentctl_linked_notes/notes/a19_given_a_format_4_spec|A19 — Given a format-4 spec]]
- [[specs/agentctl_linked_notes/notes/a20_given_the_finished_templates|A20 — Given the finished templates]]
- [[specs/agentctl_linked_notes/notes/a21_given_the_rewritten_docs_guides_planning|A21 — Given the rewritten docs/guides/planning.md]]

## States

- **No `notes/` folder** — every note rule is vacuous, as the identifier rule already is; a
  format-4 spec's `decisions:` ids then all dangle, which is the point.
- **A note with no frontmatter** — kind, topic and id read as null; the kind, tag and topic
  issues all fire, and its body is the whole file.
- **A note nothing references** — an orphan behaviour or decision note is reported (A10); an
  orphan entity, component, rule or term note is not, as today.
- **A step citing nothing** — no Decisions and no acceptance section in its brief, as today.
- **A plan with no decisions at all** — legal; the `## Decisions` list may be empty.

## Breakpoints

None — `agentctl` is a CLI and a set of markdown rules.

## Deletions and replaced behaviour

- Nothing is removed. Every format-3 path stays: the Decisions table regex, `decisionRows` and
  `acceptanceLines` all keep running for format-3 specs, and no existing spec is touched.
- `_acceptanceFor` in `chain_issue.dart` becomes a public function so its format-4 branch can be
  tested without GitHub.
- The identifier rule's private bodies map is replaced by the shared one this feature adds; its
  behaviour does not change.

## Non-functional requirements

- ≥ 90 % line coverage on every new or changed lib file (per chain).
- Every new rule is a pure function over a `Plan`, its notes and a bodies map, tested without a
  temp directory, a git repository or a process wherever the function allows it.
- Each new issue message is exactly the text its note gives, asserted with `contains`.

## Out of scope

- Migrating any existing spec to format 4, including the in-flight `custom_themes`, and any
  command that would migrate one.
- `docs/workflow/*` (`agentic_workflow.md`, `workflow_enforcement.md`, the reporting notes).
- `docs-check`: it keeps validating frontmatter for sources and milestones only; the spec-note
  rules live in `plan-check`, which knows the topic.
- Numbering ids for the planner, reflowing a note's prose, or any check that a decision note's
  text reads well.
- Changing what the quality-reviewer, skeptic or finding-fixer briefs hold; they point at paths
  today and still will.

## Wireframes

```mermaid
flowchart LR
  R[requirements.md<br/>A-links] --> N
  P[plan.md<br/>D-links] --> N
  S["step file<br/>decisions: [D22]<br/>cases cite (A3)"] --> N
  N["notes/<br/>a3_*.md kind: behaviour<br/>d22_*.md kind: decision"]
  N --> C[plan-check<br/>ids, links, orphans, copies]
  N --> B[brief builder<br/>chain issue, spec-reviewer]
```

## Open questions

None open; everything settled is in the plan's Decisions.

## Decisions

Settled during planning — see the **Decisions** list of links in `plan.md` beside this note.
