---
tags:
  - spec-note
topic: agentctl_repo
kind: rule
---
# Additive migration

How one throwing interface becomes an `Either` interface without a step that breaks its
callers. Every step leaves `tool/agentctl` green.

## Facts

Two shapes, by how far the interface's callers reach.

**Few callers** (git, `AgentRunner`, `ProcessControl`, `SandboxLauncher`, `Clock`):

1. Add the `Either` interface and its adapter (strict step, the adapter's own tests).
2. Let the old class delegate to it (`Git` and `Repo` call the git repository with `.orThrow()`),
   so callers keep compiling.
3. Migrate the callers, one to three files per step (`tdd: refactor`): take the interface as a
   parameter, call `await x.call(...).orThrow()`.
4. Delete the old class once nothing uses it.

**Callers that pass the object to each other** (`GitHub`, `Board`: the chain run, feature
lifecycle, tracking, stack and milestones hand it around, so a parameter type can't change one
file at a time):

1. Add the `Either` interfaces and the transitional passthrough `LegacyOrThrow`, in
   `core/failure_bridge.dart` beside the real `orThrow` (04-03).
2. Fold every call site in place: `await gh.findPr(...).orThrow()`. With the old interface the
   passthrough returns the same future; nothing changes yet (04-04 to 04-06).
3. Move `GhCli`/`GhBoard`'s logic into the native adapters, the old classes forwarding to them
   (05-02 to 05-04).
4. Flip: delete the old interface and add `typedef GitHub = GitHubRepositoryInterface;` (likewise
   `Board`). Every folded call site now unwraps an `Either` with no edit; the implementations
   (`RedactingGitHub`, the fakes) switch in the same step (05-05, 05-06).
5. The entry points resolve the adapters; the `GhCli`/`GhBoard` shims and the passthrough go
   (07-07 to 07-09). The `GitHub`/`Board` typedefs stay, `ponytail:`, until agentctl_commands
   moves their users.

Always:

- A temporary default (`GitRepositoryInterface? git` → `git ?? GitRepository(ws, InfraRetry())`)
  is allowed inside the feature; the step that ends the migration removes it.
- Moved public types stay importable from their old file through an `export` line until
  `agentctl_commands` cleans up; importers are not rewritten for a move.
- A case name never changes, and no matcher changes: only setup, imports, and a receiver built
  inside an `expect(...)` or needing `.orThrow()` (D14).

## Decisions

D7, D8, D9, D10.
