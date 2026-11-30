---
tags:
  - spec-note
topic: agentctl_integration_test
kind: behaviour
id: A4
---
# A4 · A device verify command is accepted, wrong forms are rejected

Given `verify: ["cd apps/smriti && flutter test --no-pub -d linux integration_test/flows/launch_test.dart"]`, when plan-check runs, then it reports no verify issue. It reports one issue each for:

- `… flutter test --no-pub -d chrome integration_test/flows/launch_test.dart` — `verify "<command>" runs on device chrome: only -d linux is supported`;
- `… flutter test --no-pub integration_test/flows/launch_test.dart` — `verify "<command>" runs an integration_test file without -d linux`;
- `… flutter test --no-pub -d linux test/foo_test.dart` — `verify "<command>" runs test/foo_test.dart on a device: -d linux takes integration_test files only`.

And `cd apps/smriti && flutter test --no-pub -x golden test/a_test.dart` is no longer reported as a whole-package run.

## Decisions

[[specs/agentctl_integration_test/notes/d6_linux_packages|D6]], [[specs/agentctl_integration_test/notes/d10_value_options|D10]]
