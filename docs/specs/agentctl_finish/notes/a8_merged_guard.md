---
tags:
  - spec-note
topic: agentctl_finish
kind: behaviour
id: A8
---
# A8 · Only a finished spec

Given GitHub has no PR from `feat-t` into `dev`, an open or a closed one, or the `gh` call fails,
when `migrate-notes t` runs without `--force`, then it exits 2 with
`feat-t is not merged into dev; pass --force to migrate anyway` (after a failed call, followed by
the `gh` error on the next line) and writes nothing. Given the PR is merged, then it migrates.
Given `--force`, then GitHub is never asked.

## Decisions

D11.
