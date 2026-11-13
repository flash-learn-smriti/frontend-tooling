---
tags:
  - spec-note
topic: agentctl_finish
kind: behaviour
id: A1
---
# A1 · Bullets become behaviour notes

Given `requirements.md` of spec `t` holds `- **A1** — Given a deck, when it opens,` with the
continuation line `  then the cards show. ^a1`, and `- **A2** — Then it saves.`, when
`migrate-notes t --force` runs, then `notes/a1_given_a_deck.md` is written as

```
---
tags:
  - spec-note
topic: t
kind: behaviour
id: A1
---
# A1 · Given a deck

Given a deck, when it opens,
then the cards show.
```

and `notes/a2_then_it_saves.md` alike with the title `Then it saves`; each bullet, its
continuation lines included, is replaced in place by one line
`- [[specs/t/notes/a1_given_a_deck|A1 — Given a deck]]`. The title is the words before the
first comma, at most six, markdown and trailing punctuation stripped; the slug is the title in
lower snake case.

## Decisions

D7, D8, D9.
