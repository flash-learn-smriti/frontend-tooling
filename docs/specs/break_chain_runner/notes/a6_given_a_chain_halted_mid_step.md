---
tags:
  - spec-note
topic: break_chain_runner
kind: behaviour
id: A6
---
# A6 · Given a chain halted mid-step by

Given a chain halted mid-step by today's code (trailers, `current.json`, the halt
memory and a review state on disk), when the split code re-runs it, then it resumes at the
same unit with the same session decision as today — pinned by the existing resume, halt
memory and review-resume cases.
