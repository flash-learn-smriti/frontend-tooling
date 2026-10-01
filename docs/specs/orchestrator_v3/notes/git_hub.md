---
tags:
  - spec-note
topic: orchestrator_v3
kind: component
---
# GitHub

`tool/agentctl/lib/src/orchestrator/github.dart`: `abstract interface class GitHub`, implemented by `GhCli(shell, cwd)` over the `gh` CLI, and in tests by [[specs/orchestrator_v3/notes/fake_git_hub|FakeGitHub]].

- `GhCli._gh(args, {input})` runs `gh`; a literal `@INPUT` arg is replaced by a temp file holding `input`; failure throws `GateError`; returns trimmed stdout. GraphQL goes through `_gh(['api', 'graphql', '--input', '@INPUT'], input: jsonEncode({...}))`.
- REST pattern to copy: `addSubIssue` — read the child's numeric `.id` with `gh api repos/{owner}/{repo}/issues/N --jq .id`, then POST with `-F`, swallowing an "already" error.
- Models: `PullRequest(number, url, state, {isDraft})` with `merged`; `Issue(number, url, state)` with `open`. This feature widens both (02-01, 03-02).
- Wired in `lib/agentctl.dart` as `GitHub gh() => GhCli(ws.shell, ws.root)`.
- `GhCli` is tested with a recording `Shell` (`lib/src/shell.dart`: `run(exe, args, {cwd})`, `runWithEnv`) that returns canned `ProcResult`s — assert the exact `gh` argv.
