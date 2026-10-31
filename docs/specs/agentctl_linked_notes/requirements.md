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

- **A1** — Given a note file whose frontmatter holds `tags: [spec-note]` (flow or block),
  `topic: topic`, `kind: decision` and `id: D2`, when the spec's notes are loaded, then the note
  carries those four values and a body with the frontmatter stripped and trimmed; an absent key
  reads as null.
- **A2** — Given a spec whose `notes/` folder holds two `.md` files and one `.png`, when its
  notes are loaded, then the two notes come back in path order and nothing else; a spec with no
  `notes/` folder has none.
- **A3** — Given a spec, when its bodies are collected, then `requirements.md` and `plan.md`
  appear under their paths with their frontmatter stripped, and every step under its path with
  its body; a missing `requirements.md` or `plan.md` is left out.
- **A4** — Given a note whose `kind:` is `decison`, one without the `spec-note` tag and one
  whose `topic:` is another spec's, when the notes are checked, then each gets one issue, and
  the `kind` issue names the six allowed kinds.
- **A5** — Given a behaviour note with no `id:`, a decision note with `id: X2` and an entity
  note carrying `id: A9`, when the notes are checked, then each gets one issue.
- **A6** — Given two notes of the spec both declaring `id: A1`, when the notes are checked, then
  one issue names the spec and both note paths.
- **A7** — Given a format-4 spec, when a step's `decisions:` names `D22` and no decision note
  declares it, then `plan-check` reports `decision D22 has no note`; with the note it reports
  nothing, and the format-3 message `decision D22 is not in plan.md` is never reported at
  format 4.
- **A8** — Given a format-4 spec whose step cites `A31` in a test case name and `A3` in another,
  when `plan-check` runs, then `A31` is reported as citing no behaviour note of the spec and
  `A3` is not.
- **A9** — Given a format-4 spec with `[[specs/topic/notes/missing]]` in `requirements.md`,
  `plan.md` and a step body, when `plan-check` runs, then each file gets an issue naming the
  file and the link.
- **A10** — Given a format-4 spec with a behaviour note no file links and a decision note linked
  only from a step, when `plan-check` runs, then the behaviour note is reported as linked from
  nowhere in `requirements.md` and the decision note as linked from nowhere in `plan.md`.
- **A11** — Given a note whose prose holds a line of 40 characters or more, when that line
  appears verbatim in `requirements.md`, `plan.md` or a step body, then `plan-check` reports it
  naming the file and the note; a line of 39 characters, one inside a fenced block on either
  side, one in frontmatter, the note's `#` heading, or a line holding only a wikilink is not
  reported, and a copy differing only in leading, trailing or repeated inner whitespace is.
- **A12** — Given a format-4 spec, when `plan.md` holds a `| D7 | … |` Decisions row or
  `requirements.md` holds an `- **A1** — Given …` bullet, then `plan-check` reports each one.
- **A13** — Given a format-3 spec with a Decisions table, inline acceptance bullets and no
  `notes/` folder, when `plan-check` runs, then it reports exactly what it reports today and no
  note rule fires.
- **A14** — Given a format-4 spec whose step names `decisions: [D2, D3]`, when the implementer's
  brief is built, then its Decisions section holds each note's body under its id and no markdown
  table; a step naming no decision has no Decisions section.
- **A15** — Given a format-4 spec whose step cites `A3`, when a brief is built, then its
  acceptance section holds the whole body of the `A3` behaviour note, blank lines and all.
- **A16** — Given a format-4 step that both cites `A3` and links `[[specs/topic/notes/a3_x]]`,
  when a brief is built, then the note's body appears once, the Linked notes section does not
  repeat it, and the note's path appears once in the brief's `inlined` list.
- **A17** — Given a format-3 spec, when a brief is built, then its Decisions section is the
  plan.md table rows and its acceptance section the requirements.md bullets, exactly as today.
- **A18** — Given a format-4 spec, when a chain's sub-issue body is rendered, then its
  acceptance section holds the bodies of the behaviour notes its steps cite; a format-3 spec
  renders the inline bullets as today.
- **A19** — Given a format-4 spec, when the spec-reviewer's brief is built for a step, then it
  names the paths of the decision notes the step declares and the behaviour notes it cites; at
  format 3 it names `plan.md` and `requirements.md` as today.
- **A20** — Given the finished templates, when `just docs-check` runs, then it is green, and
  `docs/_templates/spec_behaviour.md` and `spec_decision.md` each hold `tags: [spec-note]`,
  `topic: {{topic}}`, their `kind:` and an `id:` placeholder.
- **A21** — Given the rewritten `docs/guides/planning.md`, `/plan-feature` skill and
  `plan-critic` agent, when `just plan-check TOPIC=agentctl_linked_notes` and `just docs-check`
  run, then both are green and no file still describes decisions as a `plan.md` table row.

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

Settled during planning — see the **Decisions** table in `plan.md` beside this note.
