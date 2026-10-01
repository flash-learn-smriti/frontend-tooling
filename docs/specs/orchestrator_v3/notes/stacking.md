---
tags:
  - spec-note
topic: orchestrator_v3
kind: rule
---
# Stacking

How chains of one feature stack (requirement 4).

- Chain NN+1 starts when chain NN's PR is **ready** (open, not draft) or **merged**. It branches from `origin/feat-<t>--NN` and its PR targets `feat-<t>--NN` while NN is unmerged; once NN is merged it branches from / targets `feat-<t>`.
- Chain PRs are merged with a **merge commit**, bottom-up. Never squash: a squash-merged lower chain halts restack (A12).
- **Restack** (`restack(...)`, run by every chain preflight and by `just restack TOPIC=`), for each consecutive pair lower → upper:
  - lower closed unmerged → halt (A13);
  - lower merged but its head is not an ancestor of `origin/feat-<t>` → squash → halt (A12);
  - upper merged while lower unmerged → out of order → halt (A17);
  - lower merged → retarget the upper PR to `feat-<t>`, merge `origin/feat-<t>` into upper (A11);
  - lower has commits upper lacks (a hand fix) → merge lower into upper (A14).
- A chain that has already started (step commits, an `InProgress` record, or a dirty tree) gets **no merges into its own branch** mid-run — only its PR retarget; pending merges land at the next `just restack` or chain boundary.
- Preflight accepts any clean `feat-<t>--NN` branch as its starting point (`feature-run` ends chain N on its branch).
- Merges only, pushes are fast-forward only (`Repo.push(force: false)`); a conflict aborts the merge, pushes nothing and halts.
- `just feature-run TOPIC=` runs every chain that isn't ready or merged, in order, and stops at the first non-zero exit.
- Agents never act on review comments; you fix by hand on the chain branch with an `Agent-Phase: human` commit and the next restack carries it up.
- Chain sub-issues mirror the order as "blocked by" links (02 by 01, …); agentctl never reads them back.
