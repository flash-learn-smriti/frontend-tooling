---
id: 06-03
title: "The amended issue"
packages: [tool/agentctl]
tdd: strict
decisions: [D11]
read: []
files:
  - tool/agentctl/lib/src/chain/presentation/report/spec_issues.dart
  - tool/agentctl/templates/spec-amendment-issue.md
  - tool/agentctl/lib/src/orchestrator/github.dart
stubs: |
  // lib/src/chain/presentation/report/spec_issues.dart, in SpecIssues
  /// The spec-defect issue of an amendment committed as [sha].
  Future<void> openAmended(
    Step s,
    Map<String, Object?> dispute,
    Map<String, Object?> verdict, {
    required String sha,
    required String summary,
  }) => throw UnimplementedError('tdd-stub');
tests:
  - file: tool/agentctl/test/chain/presentation/report/spec_issues_test.dart
    cases:
      - "openAmended ensures the amended label before it creates the issue (A3)"
      - "the amended issue is titled Spec amended and labelled spec-defect and amended (A3)"
      - "its body holds the full sha, the summary, the claim and the reasoning (A3)"
      - "it is a sub-issue of the feature issue, and of none without one (A3)"
exemplar: tool/agentctl/test/chain/presentation/report/github_reporter_extras_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos lib && dart test test/structure_test.dart test/chain/presentation/report/spec_issues_test.dart"
forbid: ['\bprint\(', 'halted']
forbid_tests: ['Fixture\.create\(', 'Directory\.systemTemp', '\bProcess\.']
commit: "feat(agentctl): open the amended issue"
---
# 06-03 · Amended issue

Part of [[specs/agentctl_amend_spec/plan|plan]] · [[specs/agentctl_amend_spec/notes/spec_issues|SpecIssues]].

## Goal

An amendment is never silent: an issue labelled `amended` links its commit for a human to
review (A3).

## Do

- `lib/src/orchestrator/github.dart`: add `'amended'` to `workflowLabels`, colour `'5319E7'`,
  description `'The plan-amender changed the spec after a spec_wrong ruling'`.
- `templates/spec-amendment-issue.md`, a new file. It opens with "The arbiter ruled that the
  **spec** is wrong while step **{{step}}** of chain {{chain}} of **{{topic}}** was
  being implemented. The plan-amender amended it in {{sha}} and the run continued."
- Its sections are `## What was wrong` (`{{reasoning}}`, then the authority line),
  `## The amendment` (`{{summary}}`), `## The disputed test` and `## The implementer's claim`,
  as in `spec-defect-issue.md`. It ends with the links line and "Review the amendment in the chain
  PR."
- `spec_issues.dart`: `openAmended` of the stubs. It awaits `reporter.ensureLabel('amended')`, then
  `github.createIssue(title: '[$topic] Spec amended in ${s.id}: ${s.title}', labels:
  ['spec-defect', 'amended'], assignMe: true, …)`, then links the sub-issue as `openSpecDefect`
  does. It renders the template with `openSpecDefect`'s values plus `sha` and `summary`.
- Tests extend `spec_issues_test.dart` from step 06-02, and also write
  `spec-amendment-issue.md` into the in-memory templates. The order is pinned with `verifyInOrder`.

## Don't

- Don't add a commit-URL helper: GitHub links a full sha in an issue body (D11).
- Don't say the run halted anywhere in the new template.
