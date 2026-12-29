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

// quality-ignore: dependency-fan-out — _PlanPublish runs one publish sequence whose commit, label, issue, pull request and board steps each draw on different ports
// quality-ignore: parameter-count — publishPlan is the command entry point and its repo factory, config files, clock, board and config are separate injected inputs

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
    return _planCheckFailure(issues);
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

  final int plannedSteps = _plannedSteps(plan);
  final int? plannedDays = config == null
      ? null
      : daysFor(plannedSteps, config.stepsPerDay);
  _writePlannedCounts(ws, plan, plannedSteps, plannedDays);

  final _PlanPublish run = _PlanPublish(
    ws: ws,
    topic: topic,
    plan: plan,
    feature: feature,
    repo: repo,
    gh: gh,
    say: say,
    repoFor: repoFor,
    read: read,
    clock: clock,
    board: board,
    config: config,
    plannedDays: plannedDays,
  );
  await run.commitPlanDir();
  await repo.push(branch);
  await run.ensureLabels();
  final Links links = await run.links();
  final List<String> chainLines = await run.syncChains();
  final PullRequest pr = await run.publishPr(links, chainLines.join('\n'));
  await run.publishBoard();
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

GateResult _planCheckFailure(List<String> issues) => GateResult(
  'publish-plan',
  ok: false,
  summary: 'plan-check failed (${issues.length})',
  data: <String, Object?>{'issues': issues.take(20).toList()},
);

int _plannedSteps(Plan plan) => plan.chains
    .expand((Chain c) => c.steps)
    .where((Step s) => !s.isHuman)
    .length;

void _writePlannedCounts(
  Workspace ws,
  Plan plan,
  int plannedSteps,
  int? plannedDays,
) {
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
}

final class _PlanPublish {
  _PlanPublish({
    required this.ws,
    required this.topic,
    required this.plan,
    required this.feature,
    required this.repo,
    required this.gh,
    required this.say,
    required this.repoFor,
    required this.read,
    required this.clock,
    required this.board,
    required this.config,
    required this.plannedDays,
  });

  final Workspace ws;
  final String topic;
  final Plan plan;
  final int feature;
  final Repo repo;
  final GitHubRepositoryInterface gh;
  final Say say;
  final RepoFor repoFor;
  final String Function(String rel)? read;
  final Clock clock;
  final BoardRepositoryInterface? board;
  final AgentctlConfig? config;
  final int? plannedDays;

  String get branch => featureBranch(topic);

  Future<void> commitPlanDir() async {
    final bool hasPlanChanges = (await repo.pending()).any(
      (Change c) => c.path.startsWith('${plan.dir}/'),
    );
    if (!hasPlanChanges) {
      return;
    }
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

  Future<void> ensureLabels() async {
    for (final MapEntry<String, (String, String)> e in workflowLabels.entries) {
      await gh.ensureLabel(e.key, e.value.$1, e.value.$2).orThrow();
    }
  }

  Future<Links> links() async => Links(
    await repo.gitRepository.out(<String>[
      'remote',
      'get-url',
      'origin',
    ]).orThrow(),
    branch,
  );

  Future<List<String>> syncChains() async {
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
      final Issue issue = await _findOrCreateChainIssue(c);
      await _syncOneChain(c, issue, previousChainIssue, slots?[i], priority);
      previousChainIssue = issue.number;
      chainLines.add('- [ ] ${c.tag} ${titleOfChain(c)} — #${issue.number}');
    }
    return chainLines;
  }

  Future<Issue> _findOrCreateChainIssue(Chain c) async {
    final Issue? found = await gh
        .findIssue(chainIssueTitle(topic, c.tag, ''))
        .orThrow();
    if (found != null) {
      return found;
    }
    final Issue created = await createChainIssue(
      ws,
      plan,
      c,
      gh,
      feature,
      repoFor: repoFor,
      read: read,
    );
    say('✔ issue ${created.url}');
    return created;
  }

  Future<void> _syncOneChain(
    Chain c,
    Issue issue,
    int? blocker,
    ChainSlot? slot,
    String? priority,
  ) async {
    final ChainSync sync = ChainSync(
      tag: c.tag,
      feature: feature,
      issue: issue,
      pr: await gh.findPr(head: chainBranch(topic, c.tag)).orThrow(),
      blocker: blocker,
      slot: slot,
      priority: priority,
    );
    for (final String line in await syncChain(gh, board, sync)) {
      say('✔ $line');
    }
  }

  Future<PullRequest> publishPr(Links links, String chainLines) async {
    PullRequest? pr = await gh
        .findPr(head: branch, base: HostProfile.current.baseBranch)
        .orThrow();
    final String body = _prBody(links, chainLines);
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
    return pr;
  }

  String _prBody(Links links, String chainLines) {
    final Templates templates = Templates(ws, read: read);
    return renderFeaturePr(ws, templates, topic, feature, chainLines)
        .replaceAll(
          '(${Plan.dirOf(topic)}/requirements.md)',
          '(${links.blob(plan.requirements)})',
        )
        .replaceAll(
          '(${Plan.dirOf(topic)}/plan.md)',
          '(${links.blob('${plan.dir}/plan.md')})',
        );
  }

  Future<void> publishBoard() async {
    final BoardRepositoryInterface? b = board;
    if (b == null) {
      return;
    }
    await b.setStatus(feature, BoardStatus.ready).orThrow();
    final int? days = plannedDays;
    if (days != null) {
      await _scheduleBoard(b, days);
    }
  }

  Future<void> _scheduleBoard(BoardRepositoryInterface b, int days) async {
    final DateTime today = clock.now();
    final DateTime? existing = await b.startDate(feature).orThrow();
    final DateTime start =
        existing ?? DateTime.utc(today.year, today.month, today.day);
    await b
        .setFields(
          feature,
          estimate: days,
          start: existing == null ? start : null,
          target: start.add(Duration(days: days - 1)),
        )
        .orThrow();
  }
}
