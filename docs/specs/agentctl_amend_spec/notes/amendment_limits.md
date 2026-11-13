---
tags:
  - spec-note
topic: agentctl_amend_spec
kind: rule
---
# amendment limits

What an amendment may change. Anything else refuses it, with the issue text below; each text starts with the step file's path, except the line count.

## The rules

- **Paths.** Each edited path is the disputed step's file or the file of a later step of the same chain (a higher position in `chain.steps`). Else: `<path>: not a step file of chain <CC> at or after <id>`.
- **Parsing.** The new content parses with no `Step.parse` issue. Else: `<path>: does not parse as a step file`.
- **Keys.** Every frontmatter key but `tests`, `deps`, `files` and `passes_at_red` keeps its parsed value; a key added or removed counts as changed. Else, per key (the old file's keys in their order, then keys only the new file has): `<path>: amends <key>:`.
- **Test files.** The list of `file:` values under `tests:` is unchanged, in order; only `cases:` may change. Else: `<path>: amends the test files of tests:`.
- **Deps.** In the disputed step, `deps:` may only gain `add:` entries: every old `add:` entry stays and `remove:` is unchanged. Else: `<path>: amends deps: beyond new add: entries`. A later step's `deps:` may change freely.
- **Grown lists.** In every edited step, each old `files:` entry and each old `passes_at_red:` case is still listed, in any order. Else: `<path>: amends files: beyond new entries` or `<path>: amends passes_at_red: beyond new entries`.
- **Files cap.** `files:` lists at most `maxFiles` (3) entries. Else: `<path>: files: lists <n> files, at most 3`.
- **Body.** The text above the first `## ` heading is unchanged, and so is the list of `## ` headings, in order. Else: `<path>: amends the text above ## Goal` or `<path>: amends the ## headings`.
- **Size.** The changed lines of all edits together, counted by `changedLines`, are at most `amendLineLimit` (40). Else: `the amendment changes <n> lines, more than 40`.

`changedLines(before, after)` is the number of lines added plus lines removed in a longest-common-subsequence line diff, lines split by `LineSplitter`.

## Refusal reasons

What a refusal says, after `Not amended: `:

- a step that already has an `amend` commit: `one amendment per step: <id> was amended in <sha8>`
- `cannot_amend`: `the plan-amender could not amend the step: <summary>`
- `amended` with no edit: `the plan-amender returned no edit`
- an edit with an empty path: `the plan-amender returned an edit with no path`
- two edits of one path: `the plan-amender edited <path> twice`
- a broken rule: the issue texts above joined with `; `
- a failed plan-check: `plan-check failed after the amendment: ` and its first five issues joined with `; `
- deps that won't apply: `the amended deps: could not be applied: <message>`

## Decisions

D4, D5, D8, D9, D10.
