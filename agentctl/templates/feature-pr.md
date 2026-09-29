**{{title}}** · part of #{{issue}}

- Requirements: [`docs/specs/{{topic}}/requirements.md`]({{requirements_url}})
- Plan: [`docs/specs/{{topic}}/plan.md`]({{plan_url}})

## Chains

Each chain is one autonomous run and one PR into `{{branch}}`. Merging a chain PR accepts it;
the next chain won't start until the previous one is merged.

{{chains}}

<!-- Rendered by agentctl from tool/agentctl/templates/feature-pr.md; edits are overwritten. -->
