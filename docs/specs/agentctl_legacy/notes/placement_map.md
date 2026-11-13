---
tags:
  - spec-note
topic: agentctl_legacy
kind: term
---
# Placement map

Where every legacy file of `tool/agentctl/lib/src/` goes, and which test moves with it. Paths are
under `tool/agentctl/`; `lib/src/` and `test/` are left off the right-hand side where obvious.
A split file names each new home. The map was checked against the import rules (D5) over the
simulated final tree.

## Facts

| Old (`lib/src/…`) | New (`lib/src/…`) | Test that moves with it |
| --- | --- | --- |
| `result.dart` | `core/result.dart`; `writeReport` → `core/cli/report_file.dart` | `result_test.dart` → `core/result_test.dart` |
| `dart_source.dart` | `core/dart_source.dart` | `dart_source_test.dart` → `core/dart_source_test.dart` |
| `orchestrator/retry.dart` | `InfraFailure` → `core/infra_failure.dart`; the rest → `workspace/domain/retry.dart` | `retry_test.dart`, `orchestrator/retry_either_test.dart` → `workspace/domain/` |
| `config.dart`, `shell.dart`, `git.dart`, `orchestrator/claude.dart`, `orchestrator/board.dart` | deleted (barrels) | — |
| `orchestrator/github.dart` | `runGh` → `github/data/datasources/gh_command.dart`; `workflowLabels` → `github/domain/workflow_labels.dart`; the rest deleted | — |
| `agents/data/stream_parser.dart` | `agents/domain/stream_parser.dart` | — |
| `agents/data/models/stream_event.dart` | `agents/domain/entities/stream_event.dart` | `agents/data/models/stream_event_test.dart` → `agents/domain/entities/` |
| `feature/presentation/chain_issue.dart` | `feature/domain/chain_issue.dart` | — |
| `commands/snap.dart` | `isGoldenImage`, `goldenImagesOf` → `gates/domain/golden_images.dart`; the rest → `gates/presentation/snap_gate.dart` | — |
| `chain/presentation/chain_run.dart` | `restartCode`, `infraCode` values → `chain/domain/exit_codes.dart` (the statics stay, aliasing them) | — |
| `orchestrator/trailers.dart` | `workspace/domain/trailers.dart` | — |
| `orchestrator/roles.dart` | `agents/domain/roles.dart` | `orchestrator/roles_test.dart` → `agents/domain/` |
| `protected_paths.dart` | `workspace/domain/protected_paths.dart` | — |
| `orchestrator/templates.dart` | `workspace/domain/templates.dart` | — |
| `orchestrator/state_file.dart` | `workspace/domain/state_file.dart` | `state_file_test.dart` → `workspace/domain/` |
| `orchestrator/supervisor.dart` | `workspace/domain/supervisor.dart` | — |
| `orchestrator/locks.dart` | `workspace/domain/locks.dart` | `lock_test.dart` → `workspace/domain/` |
| `orchestrator/sdk_manifest.dart` | `workspace/domain/sdk_manifest.dart` | `sdk_manifest_test.dart` → `workspace/domain/` |
| `orchestrator/native_assets.dart` | `workspace/domain/native_assets.dart` | — |
| `orchestrator/trusted_root.dart` | `workspace/domain/trusted_root.dart` | `trusted_root_test.dart` → `workspace/domain/` |
| `orchestrator/repo.dart` | `workspace/domain/repo.dart` | `repo_retry_test.dart`, `orchestrator/repo_test.dart` → `workspace/domain/` |
| `workspace.dart` | `workspace/domain/workspace.dart` | — |
| `spec.dart` | `plan/domain/spec.dart` | `spec_frontmatter_test.dart` → `plan/domain/` |
| `milestone.dart` | `plan/domain/milestone.dart` | `milestone_test.dart` → `plan/domain/` |
| `commands/spec_docs.dart` | `plan/domain/spec_docs.dart` | `spec_docs_test.dart` → `plan/domain/` |
| `step_context.dart` | `gates/domain/step_context.dart` | `step_context_test.dart` → `gates/domain/` |
| `refactor_cases.dart` | `gates/domain/refactor_cases.dart` | `refactor_cases_test.dart` → `gates/domain/` |
| `flutter_tests.dart` | `gates/domain/flutter_tests.dart` | `flutter_tests_test.dart` → `gates/domain/` |
| `diff_coverage.dart` | `gates/domain/diff_coverage.dart` | `diff_coverage_test.dart` → `gates/domain/` |
| `gate_cache.dart` | `gates/domain/gate_cache.dart` | `gate_cache_test.dart` → `gates/domain/` |
| `commands/deps.dart` | `gates/domain/deps.dart` | `deps_test.dart` → `gates/domain/` |
| `commands/gen.dart` | `gates/domain/gen.dart` | — (`gen_entry_test.dart` stays; its closure constant names the new path) |
| `orchestrator/agentctl_codegen.dart` | `gates/domain/agentctl_codegen.dart` | `agentctl_codegen_test.dart` → `gates/domain/` |
| `orchestrator/gate_runner.dart` | `gates/domain/gates.dart` | — |
| `commands/red.dart` | `gates/presentation/red_gate.dart` | `red_gate_test.dart` → `gates/presentation/` |
| `commands/green.dart` | `gates/presentation/green_gate.dart` | `commands/green_test.dart` → `gates/presentation/green_gate_test.dart` |
| `commands/polish.dart` | `gates/presentation/polish_gate.dart` | `polish_test.dart` → `gates/presentation/polish_gate_test.dart` |
| `commands/bench.dart` | `gates/presentation/bench_gate.dart` | — |
| `commands/docs_check.dart` | `gates/presentation/docs_check.dart` | `docs_check_test.dart` → `gates/presentation/` |
| `commands/motion_check.dart` | `gates/presentation/motion_check.dart` | `motion_check_test.dart` → `gates/presentation/` |
| `commands/agent_tools.dart` | `gates/presentation/agent_tools.dart` | `agent_tools_test.dart` → `gates/presentation/` |
| `orchestrator/paths.dart` | `chain/domain/state_paths.dart` | — |
| `orchestrator/gate_override.dart` | `chain/domain/gate_override.dart` | `orchestrator/gate_override_test.dart` → `chain/domain/` |
| `orchestrator/halt_memory.dart` | `chain/domain/halt_memory.dart` | `orchestrator/halt_memory_test.dart`, `orchestrator/halt_record_test.dart`, `halt_memory_tree_test.dart` → `chain/domain/` |
| `orchestrator/ledger.dart` | `chain/domain/ledger.dart` | `orchestrator/ledger_test.dart`, `orchestrator/in_progress_test.dart` → `chain/domain/` |
| `orchestrator/status.dart` | `chain/domain/status_file.dart` | `orchestrator/status_file_record_test.dart` → `chain/domain/` |
| `orchestrator/pr_body.dart` | `chain/domain/pr_body.dart` | — |
| `orchestrator/agent_settings.dart` | `agents/domain/agent_settings.dart` | — |
| `commands/probe_context.dart` | `agents/presentation/probe_context.dart` | `probe_context_test.dart` → `agents/presentation/` |
| `orchestrator/secrets.dart` | `feature/domain/secrets.dart` | `secrets_test.dart` → `feature/domain/` |
| `orchestrator/tracking.dart` | `feature/domain/tracking.dart` | `tracking_test.dart` → `feature/domain/` |
| `orchestrator/stack.dart` | `feature/domain/stack.dart` | `stack_test.dart` → `feature/domain/` |
| `orchestrator/lifecycle.dart` | `feature/presentation/lifecycle.dart` | `lifecycle_test.dart` → `feature/presentation/` |
| `orchestrator/milestones.dart` | `feature/presentation/publish_milestone.dart` | `publish_milestone_test.dart` → `feature/presentation/` |
| `estimates.dart` | `reporting/domain/estimates.dart` | `estimates_test.dart` → `reporting/domain/` |
| `orchestrator/run_notes.dart` | `reporting/domain/run_notes.dart` | `run_notes_test.dart` → `reporting/domain/` |
| `orchestrator/run_stats.dart` | `reporting/domain/run_stats.dart` | — |
| `orchestrator/entry.dart` | `core/di/chain_run_root.dart` | — |

- Every other test file stays where it is: the multi-subject flat tests (`orchestrator_units_test.dart`,
  `workflow_git_test.dart`, `orchestrator/clock_sites_test.dart`, `orchestrator/fs_failures_test.dart`,
  `orchestrator/gate_fingerprint_test.dart`, `supervision_test.dart`, `self_hosting_test.dart`,
  `restack_test.dart`, `feature_run_test.dart`, `github_cli_test.dart`, `workspace_gate_test.dart`), `e2e/`, `support/`.

## Decisions

D3, D11, D18.
