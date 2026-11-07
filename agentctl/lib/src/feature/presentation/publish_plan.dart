import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/workspace/domain/clock.dart';
import 'package:agentctl/src/workspace/domain/repositories/config_files.dart';

import '../../chain/domain/chain_titles.dart'
    show chainIssueTitle, featureIssueNumber, titleOfChain;
import '../../chain/domain/entities/agentctl_config.dart';
import '../../chain/domain/pr_body.dart';
import '../../chain/domain/state_paths.dart';
import '../../core/failure_bridge.dart';
import '../../github/domain/entities/board_config.dart';
import '../../github/domain/repositories/board_repository_interface.dart';
import '../../github/domain/repositories/git_hub_repository_interface.dart';
import '../../github/domain/workflow_labels.dart';
import '../../plan/domain/milestone.dart' show daysFor;
import '../../plan/domain/plan_rules.dart';
import '../../plan/domain/spec.dart';
import '../../plan/domain/spec_docs.dart' show setFrontmatterValue;
import '../../workspace/domain/repo.dart';
import '../../workspace/domain/templates.dart';
import '../../workspace/domain/workspace.dart';
import '../domain/chain_issue.dart';
import '../domain/local_env.dart';
import '../domain/tracking.dart';

/// Commits the plan, creates the labels and one sub-issue per chain, and
/// opens the draft feature PR into `dev`. Safe to re-run.
Future<GateResult> publishPlan(
  Workspace ws,
  String topic,
  GitHubRepositoryInterface gh,
  Say say, {
  required RepoFor repoFor,
  BoardRepositoryInterface? board,
  AgentctlConfig? config,
  String Function(String rel)? read,
  required ConfigFiles configFiles,
  required Clock clock,
}) async {
  final plan = Plan.load(ws, topic);
  final issues = await planIssuesAtBase(
    ws,
    plan,
    git: repoFor(ws).gitRepository,
    config: configFiles.at(ws.abs('tool/agentctl/config.yaml')),
  );
  if (issues.isNotEmpty) {
    return GateResult(
      'publish-plan',
      ok: false,
      summary: 'plan-check failed (${issues.length})',
      data: {'issues': issues.take(20).toList()},
    );
  }
  await board?.ensureReady().orThrow();
  final repo = repoFor(ws, read: read);
  final branch = featureBranch(topic);
  if (await repo.gitRepository.branch().orThrow() != branch) {
    throw GateError('publish-plan runs on $branch in the feature worktree');
  }
  final feature = featureIssueNumber(ws.read(plan.requirements));
  if (feature == null) {
    throw GateError(
      '${plan.requirements} has no GitHub issue — fill the **GitHub issue** cell',
    );
  }

  // Human chains have no measured actuals, so they don't count as planned.
  final plannedSteps = plan.chains
      .expand((c) => c.steps)
      .where((s) => !s.isHuman)
      .length;
  final plannedDays = config == null
      ? null
      : daysFor(plannedSteps, config.stepsPerDay);
  var requirementsDoc = ws.read(plan.requirements);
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

  if ((await repo.pending()).any((c) => c.path.startsWith('${plan.dir}/'))) {
    await repo.commit(
      subject: 'docs($topic): plan',
      body:
          '${plan.chains.length} chains, '
          '${plan.chains.fold(0, (n, c) => n + c.steps.length)} steps.',
      trailers: {'Topic': topic, 'Phase': 'plan'},
      scope: CommitScope(
        allowed: (path) => path.startsWith('${plan.dir}/'),
        include: (c) => c.path.startsWith('${plan.dir}/'),
      ),
    );
    say('✔ committed ${plan.dir}');
  }
  await repo.push(branch);

  for (final e in workflowLabels.entries) {
    await gh.ensureLabel(e.key, e.value.$1, e.value.$2).orThrow();
  }

  final templates = Templates(ws, read: read);
  final links = Links(
    await repo.gitRepository.out(['remote', 'get-url', 'origin']).orThrow(),
    branch,
  );
  final chainLines = <String>[];
  int? previousChainIssue;
  // Before the feature's own fields move: chains start on its Start date.
  final (slots, priority) = await chainFields(
    board,
    plan,
    feature,
    config,
    clock: clock,
  );
  for (final (i, c) in plan.chains.indexed) {
    var issue = await gh.findIssue(chainIssueTitle(topic, c.tag, '')).orThrow();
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
    for (final line in await syncChain(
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

  var pr = await gh.findPr(head: branch, base: 'dev').orThrow();
  final body =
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
          base: 'dev',
          title: titleOfTopic(topic),
          body: body,
        )
        .orThrow();
    say('✔ draft PR ${pr.url}');
  } else {
    await gh.editPr(pr.number, body: body).orThrow();
  }
  if (await linkPr(gh, pr, feature)) say('✔ ${pr.url} linked to #$feature');

  if (board != null) {
    await board.setStatus(feature, BoardStatus.ready).orThrow();
    if (plannedDays != null) {
      final today = clock.now();
      final existing = await board.startDate(feature).orThrow();
      final start =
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
    data: {'pr': pr.url, 'next': 'just chain TOPIC=$topic N=01'},
  );
}
