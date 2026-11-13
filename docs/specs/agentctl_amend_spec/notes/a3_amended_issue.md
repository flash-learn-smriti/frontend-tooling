---
tags:
  - spec-note
topic: agentctl_amend_spec
kind: behaviour
id: A3
---
# A3 · the amended issue

Given an amendment committed as `abc12345…` for 01-02, when [[specs/agentctl_amend_spec/notes/spec_issues|SpecIssues]] opens the amended issue, then:
- the `amended` label is ensured before the issue is created;
- the issue is titled `[topic] Spec amended in 01-02: <title>` and labelled `spec-defect` and `amended`;
- its body holds the full sha (GitHub links it), the summary, the dispute's claim and the ruling's reasoning;
- it is a sub-issue of the feature issue when there is one;
- the run does not halt.

## Decisions

D11.
