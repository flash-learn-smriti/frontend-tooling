import 'package:agentctl/src/chain/domain/chain_titles.dart'
    show chainIssueTitle, featureIssueNumber, titleOfChain;
import 'package:agentctl/src/chain/domain/entities/agentctl_config.dart';
import 'package:agentctl/src/chain/domain/pr_body.dart';
import 'package:agentctl/src/chain/domain/state_paths.dart';
import 'package:agentctl/src/core/failure_bridge.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/feature/domain/chain_issue.dart';
import 'package:agentctl/src/feature/domain/local_env.dart';
import 'package:agentctl/src/feature/domain/tracking.dart';
import 'package:agentctl/src/github/domain/entities/board_config.dart';
import 'package:agentctl/src/github/domain/entities/github_entities.dart';
import 'package:agentctl/src/github/domain/repositories/board_repository_interface.dart';
import 'package:agentctl/src/github/domain/repositories/git_hub_repository_interface.dart';
import 'package:agentctl/src/github/domain/workflow_labels.dart';
import 'package:agentctl/src/plan/domain/milestone.dart' show daysFor;
import 'package:agentctl/src/plan/domain/plan_rules.dart';
import 'package:agentctl/src/plan/domain/spec.dart';
import 'package:agentctl/src/plan/domain/spec_docs.dart'
    show setFrontmatterValue;
import 'package:agentctl/src/workspace/domain/clock.dart';
import 'package:agentctl/src/workspace/domain/entities/git_entities.dart';
import 'package:agentctl/src/workspace/domain/host_profile.dart';
import 'package:agentctl/src/workspace/domain/repo.dart';
import 'package:agentctl/src/workspace/domain/repositories/config_files.dart';
import 'package:agentctl/src/workspace/domain/templates.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';

Future<GateResult> publishPlan(
  Workspace ws,
  String topic,
  GitHubRepositoryInterface gh,
  Say say, {
  required RepoFor repoFor,
  required ConfigFiles configFiles,
  required Clock clock,
  BoardRepositoryInterface? board,
  AgentctlConfig? config,
  String Function(String rel)? read,
}) async {
  final Plan plan = Plan.load(ws, topic);
  final List<String> issues = await planIssuesAtBase(
    ws,
    plan,
    git: repoFor(ws).gitRepository,
    config: configFiles.at(
      ws.abs(HostProfile.current.agentctlPath('config.yaml')),
    ),
  );
  if (issues.isNotEmpty) {
    return GateResult(
      'publish-plan',
      ok: false,
      summary: 'plan-check failed (${issues.length})',
      data: <String, Object?>{'issues': issues.take(20).toList()},
    );
  }
  await board?.ensureReady().orThrow();
  final Repo repo = repoFor(ws, read: read);
  final String branch = featureBranch(topic);
  if (await repo.gitRepository.branch().orThrow() != branch) {
    throw GateError('publish-plan runs on $branch in the feature worktree');
  }
  final int? feature = featureIssueNumber(ws.read(plan.requirements));
  if (feature == null) {
    throw GateError(
      '${plan.requirements} has no GitHub issue — fill the **GitHub issue** cell',
    );
  }

  final int plannedSteps = plan.chains
      .expand((Chain c) => c.steps)
      .where((Step s) => !s.isHuman)
      .length;
  final int? plannedDays = config == null
      ? null
      : daysFor(plannedSteps, config.stepsPerDay);
  String requirementsDoc = ws.read(plan.requirements);
  requirementsDoc = setFrontmatterValue(
    requirementsDoc,
    'planned_steps',
    '$plannedSteps',
  );
  if (plannedDays != null) {
    requirementsDoc = setFrontmatterValue(
      requirementsDoc,
      'planned_days',
      '$plannedDays',
    );
  }
  ws.write(plan.requirements, requirementsDoc);

  if ((await repo.pending()).any(
    (Change c) => c.path.startsWith('${plan.dir}/'),
  )) {
    await repo.commit(
      subject: 'docs($topic): plan',
      body:
          '${plan.chains.length} chains, '
          '${plan.chains.fold(0, (int n, Chain c) => n + c.steps.length)} steps.',
      trailers: <String, String>{'Topic': topic, 'Phase': 'plan'},
      scope: CommitScope(
        allowed: (String path) => path.startsWith('${plan.dir}/'),
        include: (Change c) => c.path.startsWith('${plan.dir}/'),
      ),
    );
    say('✔ committed ${plan.dir}');
  }
  await repo.push(branch);

  for (final MapEntry<String, (String, String)> e in workflowLabels.entries) {
    await gh.ensureLabel(e.key, e.value.$1, e.value.$2).orThrow();
  }

  final Templates templates = Templates(ws, read: read);
  final Links links = Links(
    await repo.gitRepository.out(<String>[
      'remote',
      'get-url',
      'origin',
    ]).orThrow(),
    branch,
  );
  final List<String> chainLines = <String>[];
  int? previousChainIssue;
  final (List<ChainSlot>? slots, String? priority) = await chainFields(
    board,
    plan,
    feature,
    config,
    clock: clock,
  );
  for (final (int i, Chain c) in plan.chains.indexed) {
    Issue? issue = await gh
        .findIssue(chainIssueTitle(topic, c.tag, ''))
        .orThrow();
    if (issue == null) {
      issue = await createChainIssue(
        ws,
        plan,
        c,
        gh,
        feature,
        repoFor: repoFor,
        read: read,
      );
      say('✔ issue ${issue.url}');
    }
    for (final String line in await syncChain(
      gh,
      board,
      tag: c.tag,
      feature: feature,
      issue: issue,
      pr: await gh.findPr(head: chainBranch(topic, c.tag)).orThrow(),
      blocker: previousChainIssue,
      slot: slots?[i],
      priority: priority,
    )) {
      say('✔ $line');
    }
    previousChainIssue = issue.number;
    chainLines.add('- [ ] ${c.tag} ${titleOfChain(c)} — #${issue.number}');
  }

  PullRequest? pr = await gh
      .findPr(head: branch, base: HostProfile.current.baseBranch)
      .orThrow();
  final String body =
      renderFeaturePr(ws, templates, topic, feature, chainLines.join('\n'))
          .replaceAll(
            '(${Plan.dirOf(topic)}/requirements.md)',
            '(${links.blob(plan.requirements)})',
          )
          .replaceAll(
            '(${Plan.dirOf(topic)}/plan.md)',
            '(${links.blob('${plan.dir}/plan.md')})',
          );
  if (pr == null) {
    pr = await gh
        .createPr(
          head: branch,
          base: HostProfile.current.baseBranch,
          title: titleOfTopic(topic),
          body: body,
        )
        .orThrow();
    say('✔ draft PR ${pr.url}');
  } else {
    await gh.editPr(pr.number, body: body).orThrow();
  }
  if (await linkPr(gh, pr, feature)) {
    say('✔ ${pr.url} linked to #$feature');
  }

  if (board != null) {
    await board.setStatus(feature, BoardStatus.ready).orThrow();
    if (plannedDays != null) {
      final DateTime today = clock.now();
      final DateTime? existing = await board.startDate(feature).orThrow();
      final DateTime start =
          existing ?? DateTime.utc(today.year, today.month, today.day);
      await board
          .setFields(
            feature,
            estimate: plannedDays,
            start: existing == null ? start : null,
            target: start.add(Duration(days: plannedDays - 1)),
          )
          .orThrow();
    }
  }
  return GateResult(
    'publish-plan',
    ok: true,
    summary: 'plan published: ${pr.url}',
    data: <String, Object?>{
      'pr': pr.url,
      'next': 'just chain TOPIC=$topic N=01',
    },
  );
}
