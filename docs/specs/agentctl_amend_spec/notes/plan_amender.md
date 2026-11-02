---
tags:
  - spec-note
topic: agentctl_amend_spec
kind: component
---
# PlanAmender

The run collaborator that asks the plan-amender role for an [[specs/agentctl_amend_spec/notes/amendment|Amendment]] and applies it to the spec, in the order [[specs/agentctl_amend_spec/notes/amend_sequence|amend sequence]] gives.

Where it lives: `tool/agentctl/lib/src/chain/presentation/agents/plan_amender.dart`, `PlanAmender` (`@LazySingleton(scope: 'run')`, beside `Arbiter`).

## Facts

- `propose(s, dispute, verdict, phase:)` launches the role under `<id>/<phase>/amend`; `apply` validates, writes, checks, commits and reloads. Both return `Either<String, …>`, the Left being the refusal reason.
- It never opens an issue and never throws `Halt` for a refusal: [[specs/agentctl_amend_spec/notes/spec_disputes|SpecDisputes]] does both.
- Its constructor takes `ctx`, `store`, `ws`, `agents` (`AgentLauncher`), `committer`, `checker` ([[specs/agentctl_amend_spec/notes/plan_checker|PlanChecker]]), `dependencies` and `infra`.

## Decisions

D2, D6, D7, D17.
