---
tags:
  - spec-note
topic: agentctl_repo
kind: behaviour
id: A3
---
# A3 · Given the JSON gh pr list

Given the JSON `gh pr list --json` prints, when it is parsed into a `PullRequestDto` and mapped, then the `PullRequest` has the number, url, state, draft flag, base (`baseRefName`), head (`headRefName`), head sha (`headRefOid`), body and linked issues (`closingIssuesReferences`) today's mapper gives; a REST issue's lower-case `state` is upper-cased, as `_issue` does today.
