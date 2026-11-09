---
id: 01-08
title: The migrate-notes gate function
packages: [tool/agentctl]
tdd: strict
decisions: [D2, D11, D12]
read: []
files:
  - tool/agentctl/lib/src/plan/presentation/migrate_notes.dart
stubs: |
  // migrate_notes.dart
  Future<GateResult> migrateNotes(
    Workspace ws,
    String topic, {
    required GitHubRepositoryInterface gh,
    required bool force,
    required Future<List<String>> Function() planIssues,
  }) => throw UnimplementedError('tdd-stub');
tests:
  - file: tool/agentctl/test/plan/presentation/migrate_notes_test.dart
    cases:
      - "refuses a spec without a merged PR into dev, or when GitHub fails, and writes nothing (A8)"
      - "migrates a spec whose PR is merged and lists the changed files sorted, and a second run reports nothing to migrate with changed empty (A6, A8, A10)"
      - "never asks GitHub when forced (A8)"
      - "refuses a folder without plan.md or requirements.md before asking GitHub (A9)"
      - "refuses on a conflict naming the file and writes nothing (A7)"
      - "is ok only when the note rules pass, listing them and counting the other plan-check issues (A10)"
exemplar: tool/agentctl/test/plan/domain/spec_notes_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos lib && dart test test/plan/presentation/migrate_notes_test.dart"
forbid: ['\bprint\(', '\bdart:io\b', 'actual_days', '\*\*Status\*\*']
forbid_tests: ['Fixture\.create\(', 'Directory\.systemTemp', '\bProcess\.']
commit: "feat(agentctl): migrate-notes gate function"
---
# 01-08 · migrate-notes

Part of [[specs/agentctl_finish/plan|plan]] · [[specs/agentctl_finish/notes/migrate_notes|migrate-notes]] · [[specs/agentctl_finish/notes/note_migration|NoteMigration]] · [[specs/agentctl_finish/notes/note_rules|note rules]].

## Goal

`migrateNotes` guards, computes, writes and judges one spec's migration (A7, A8, A9, A10).

## Do

- In order: for `plan.md` then `requirements.md` under `Plan.dirOf(topic)`, a missing one throws `GateError('<dir> is not a spec: no <file>')`. Unless `force`, `gh.findPr(head: featureBranch(topic), base: 'dev')`: a `Left`, `null` or a PR that is not `merged` throws `GateError('<branch> is not merged into dev; pass --force to migrate anyway')`, the `Left`'s `message` on a second line.
- `noteMigration(ws, Plan.load(ws, topic))`; any conflicts throw one `GateError` of them joined by `\n`. Else `ws.write` each of `writes`, in path order.
- Then `issues = format4Issues(ws, Plan.load(ws, topic))` and `other_issues` = the entries of `await planIssues()` not in `issues`.
- Return `GateResult('migrate-notes', ok: issues.isEmpty, summary: …, data: {'changed': sorted paths, 'issues': issues, 'other_issues': n})`, with the summary text from the migrate-notes note.
- Tests: an in-memory `Workspace('/w', RecordingShell(), files: MemoryFileStore())` holding an old spec under `docs/specs/topic/`; `FakeGitHub` from `test/support/fake_github.dart`, seeded through `prs['feat-topic'] = PullRequest(9, 'u', 'MERGED', base: 'dev', head: 'feat-topic')` (or `'OPEN'`), failed through `failures['findPr'] = 1`, its `calls` checked for no `findPr` when forced. `planIssues` is a stub returning a fixed list. The last case's spec has a step citing an example id no bullet declares.

## Don't

- Don't read the Status cell or `actual_days` (D11).
- Don't write a file before every check has passed (D10).
