---
tags:
  - spec-note
topic: agentctl_commands
kind: term
---
# Split map

Where every declaration of the six oversized files goes. Paths are under
`tool/agentctl/lib/src/`; the step that moves each group is in brackets.

## Facts

**`commands/orchestrator_gates.dart` (756 lines)** — deleted in 02-05.

- `gates/domain/human_only_failures.dart`: `humanOnlyFailures`, its own `_agentctlDir` [02-01]
- `gates/presentation/test_snapshots.dart`: `snapshotAt`, `_now` as `snapshotNow` [02-01]
- `gates/presentation/quick_gate.dart`: `quick`, `readAllowRemoved` (`files` required),
  `_name`, `_analyzeAndTest`, `_changedTests`, `_declarations`, `_gainedTest` [02-02]
- `gates/presentation/workspace_gate.dart`: `coverageThreshold`, `testPackages`,
  `workspaceGate`, `_agentctlSuite`, `_failureReport`, a private `_agentctlDir` [02-04]
- `gates/presentation/refactor_verdict.dart`: `_RefactorVerdict` as `RefactorVerdict`,
  `_refactorVerdict` as `refactorVerdict`, `_sourcesAt`, `_sourcesNow`, `_packageName` [02-03]
- `gates/presentation/check_gate.dart`: `alwaysAllowed`, `check`, `_agentctlDir`,
  `_agentctlSource`, `_addedIn`, `_handWritten`, `_missingCases`, and any helper the
  import-only prerequisite added here [02-05]

**`orchestrator/briefs.dart` (433)** — deleted in 03-05.

- `plan/domain/spec_text.dart`: `decisionRows`, `citedExamples`, `linkedNotes`,
  `acceptanceLines`, `sections`, `fenced`, `markdownSection` [03-01]
- `agents/domain/brief_fragments.dart`: `groundRules`, `capDiff`, `failuresSection` [03-02]
- `agents/domain/lessons_file.dart`: `lessonTags`, `_lessonLine`, `lessonsFor` [03-04]
- `agents/domain/step_brief.dart`: `_frontmatter`, `linkedNotesSection`, `readEntry`, `harnessEntry`,
  `StepBrief`, `stepContext`, `_hasHarness`, `_withoutHeading`, `plannedCaseChars`,
  `briefFrameChars`, `briefTokens`, `testWriterBriefTokens` [03-05]

**`commands/plan_check.dart` (516)** — deleted in 04-06.

- `plan/domain/identifier_rules.dart`: `_fencedBlock`, `_backticked`, `_identifier`,
  `_leadingFrontmatter`, `identifierIssues`, `snakeCase` [04-03]
- `plan/domain/step_size_rules.dart`: `maxCases`, `maxFiles`, `maxDoBullets`,
  `maxExemplarLines`, `maxReadFileChars`, `sizeIssues`, `_agentctlDir`, `_isAgentctlSource`,
  `_codegen`, `_runsWholeTree`, `_namesNoTestFile`, `_cdInto`, `_flutterTest`, `_dartTest`,
  `_agentctlSuite`, `_valueOptions`, `runsGoldens` [04-04]
- `plan/domain/step_rules.dart`: `_commitSubject`, `stepIssues`, `_exemplarIssues` [04-05]
- `plan/domain/plan_rules.dart`: `planIssues`, `runnerIssues`; `planConfig` is deleted [04-06]
- `plan/presentation/plan_check.dart`: `planCheck` [04-06]

**`orchestrator/entry.dart` (614)** — keeps `runChainCommand` and `_runChain` (about 240
lines, legacy, still the construction-rule exemption).

- `chain/domain/run_env.dart`: `commonEnv` [05-01]
- `workspace/domain/host_tools.dart`: `requiredTools`, `sandboxPath`, `sandboxTools`,
  `toolsOffSandboxPath`, `requireTools`, `pinGitDir` [05-02]
- `gates/domain/gate_tooling.dart`: `requireGateSandbox`, `minBubblewrap`, `trustedHooks`,
  `snapshotTooling`, `compileAgentctl`, `_compileTrusted` [05-03]
- `agents/domain/agent_env.dart`: `_passThrough`, `agentBaseEnv`, `sandboxLayout`
  (`control` required), `writeSettings` (`files` required) [05-04, 05-05]
- `chain/presentation/run/run_config.dart`: `RunConfig`, `loadRunConfig` (`configFiles`
  required), `topicRoot` [05-06]

**`orchestrator/feature.dart` (898)** — deleted in 06-06; adds the `feature` area.

- `feature/domain/local_env.dart`: `Say`, `RepoFor`, `envDir`, `tlsDir`, `envGenerated`,
  `dummyEnv` [06-01]
- `feature/presentation/local_env_files.dart`: `copyLocalEnv`, `writeDummyEnv`, `envCheck`,
  `_copyDir` as `copyDir` [06-02]
- `feature/presentation/chain_issue.dart`: `createChainIssue`, `_acceptanceFor`, `_Links`
  [06-02]
- `feature/presentation/rollback.dart`: `rollback` [06-03]
- `feature/presentation/publish_plan.dart`: `publishPlan` [06-04]
- `feature/presentation/feature_finish.dart`: `featureFinish`, `saveRunRecords` [06-05]
- `feature/presentation/feature_start.dart`: `featureStart`, `moveSpec` [06-06]

**`lib/agentctl.dart` (525)** — its `switch` becomes the command classes (chains 07, 08);
what stays is `run(argv)`: help, the setup, the run-scope registrations, the runner and the
error tail.

## Decisions

D5, D16, D19
