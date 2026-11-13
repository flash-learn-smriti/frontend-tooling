---
id: 06-02
title: "The spec-defect issue names why the spec was not amended"
packages: [tool/agentctl]
tdd: strict
decisions: [D10]
read: []
files:
  - tool/agentctl/lib/src/chain/presentation/report/spec_issues.dart
stubs: |
  // lib/src/chain/presentation/report/spec_issues.dart, in SpecIssues
  Future<void> openSpecDefect(
    Step s,
    Map<String, Object?> dispute,
    Map<String, Object?> verdict, {
    String notAmended = '',
  }) => throw UnimplementedError('tdd-stub');
tests:
  - file: tool/agentctl/test/chain/presentation/report/spec_issues_test.dart
    cases:
      - "without notAmended the body has today's sections and no Not amended line (A13)"
      - "with notAmended the body holds **Not amended:** and the reason (A13)"
      - "the spec-defect issue is titled and labelled as today and linked under the feature issue (A13)"
exemplar: tool/agentctl/test/chain/presentation/report/github_reporter_extras_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos lib && dart test test/structure_test.dart test/chain/presentation/report/spec_issues_test.dart test/chain/presentation/phases/green_phase_test.dart"
forbid: ['\bprint\(']
forbid_tests: ['Fixture\.create\(', 'Directory\.systemTemp', '\bProcess\.']
commit: "feat(agentctl): the spec-defect issue says why the spec was not amended"
---
# 06-02 · Not amended

Part of [[specs/agentctl_amend_spec/plan|plan]] · [[specs/agentctl_amend_spec/notes/spec_issues|SpecIssues]] · [[specs/agentctl_amend_spec/notes/amendment_limits|amendment limits]].

## Goal

When an amendment is refused, the spec-defect issue a human reads says why (A13).

## Do

- `spec_issues.dart`: give `openSpecDefect` the named `notAmended` of the stubs. When it is not
  empty, the `authority` value becomes `'${verdict['authority']}\n\n**Not amended:** $notAmended'`;
  otherwise every value is today's.
- Leave `templates/spec-defect-issue.md` unchanged: `Templates.fill` renders an empty value as
  `_none_`, so a new placeholder would add a stray line to every issue.
- `test/chain/presentation/report/spec_issues_test.dart`, a new file, on `RunUnit()`:
  - write both templates from `templates/` into `/w/tool/agentctl/templates/`, as the exemplar does;
  - use `MockGitHubRepositoryInterface` (it records `labels`, which `FakeGitHub` drops) and
    `MockGitHubReporter` answering `blobUrl`;
  - set a feature issue in the run state.
- The today case asserts the body equals
  `Templates.fill(File('templates/spec-defect-issue.md').readAsStringSync(), values)` with today's
  values, so a stray line fails it.

## Don't

- Don't change the title (`[topic] Spec defect in 01-01: …`), the `spec-defect` label or
  `assignMe`.
- Don't pass `notAmended` from the green phase yet: step 06-06 does.
