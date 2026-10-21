---
id: 01-02
title: "Pin the dispatch errors"
packages: [tool/agentctl]
tdd: characterize
decisions: [D8, D9]
read: []
files: []
tests:
  - file: tool/agentctl/test/agentctl_dispatch_test.dart
    cases:
      - "no arguments print the usage on stdout and exit 2 (A2)"
      - "--help prints a usage naming every command and exits 0 (A2)"
      - "an unknown command prints one JSON error line and exits 2 (A3)"
      - "a missing positional is a JSON error naming it and exits 2 (A3)"
      - "a missing valued flag is a JSON error naming it and exits 2 (A3)"
      - "status of a topic with no run is a JSON error and exits 2 (A3)"
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/agentctl_dispatch_test.dart"
forbid: ['\bprint\(']
commit: "test(agentctl): pin the CLI's usage and dispatch errors"
---
# 01-02 · Pin the dispatch errors

Part of [[specs/agentctl_commands/plan|plan]] · [[specs/agentctl_commands/notes/cli_contract|CLI contract]].

## Goal

The command line's usage and error behaviour is pinned through the real binary before the dispatcher changes (A2, A3).

## Do

- `test/agentctl_dispatch_test.dart` runs agentctl as a subprocess, the way `test/gen_entry_test.dart` runs `bin/gen.dart`: in `setUpAll` (with a three-minute timeout), a temporary directory with `git init -q` and `Process.run(Platform.resolvedExecutable, ['compile', 'exe', '<package>/bin/agentctl.dart', '-o', '<tmp>/agentctl'])` (compiled once; `<package>` is `Directory.current.path`); each case runs `<tmp>/agentctl` with `workingDirectory` the git checkout and `environment: {'XDG_STATE_HOME': '<tmp>/state'}`; `tearDownAll` deletes the directory.
- No arguments: exit 2, stdout contains `agentctl <command>` (today's first line, and part of the generated `Usage: agentctl <command> [arguments]`). `--help`: exit 0, stdout contains each of `sandbox-settings`, `probe-context`, `status`, `run-chain`, `feature-run`, `restack`, `gh-sync`, `publish-milestone`, `feature-start`, `publish-plan`, `rollback`, `feature-finish`, `estimates`, `env-check`, `dev-env`, `check`, `chain-gate`, `quick`, `new-spec`, `plan-check`, `red`, `green`, `snap`, `bench`, `polish`, `t`, `gen`, `deps`, `docs-check`, `motion-check`, `progress` (match each as a whole word at a line's start after spaces).
- The error cases parse the last stdout line with `jsonDecode` and assert the key list is exactly `['gate', 'ok', 'error']`, `ok` is `false` and the error's first line (up to `\n`) is: `nope` → gate `nope`, `unknown command "nope"`; `plan-check` → gate `plan-check`, `plan-check: missing <topic>`; `quick t` → gate `quick`, `quick: missing --since=<value>`; `status nosuch` → gate `status`, `no run has written a status yet: <tmp>/state/agentctl/nosuch/status.json`. Each exits 2.
- Every case passes against today's code; no `lib/` file and no pubspec change.

## Don't

- Don't assert the usage text beyond the names above, or anything after an error's first line: D9 regenerates both.
- Don't pin unknown-flag behaviour: it changes on purpose (D4).
- Don't use `dart run` per case; one compile per file keeps the file under a minute.
