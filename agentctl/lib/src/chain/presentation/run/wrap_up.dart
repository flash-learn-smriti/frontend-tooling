import 'dart:convert';

import 'package:agentctl/src/agents/domain/entities/agent_entities.dart';
import 'package:agentctl/src/agents/domain/roles.dart';
import 'package:agentctl/src/chain/domain/chain_titles.dart';
import 'package:agentctl/src/chain/domain/entities/run_context.dart';
import 'package:agentctl/src/chain/domain/entities/run_state.dart';
import 'package:agentctl/src/chain/domain/ledger.dart';
import 'package:agentctl/src/chain/domain/pr_body.dart';
import 'package:agentctl/src/chain/domain/state_paths.dart';
import 'package:agentctl/src/chain/domain/status_file.dart';
import 'package:agentctl/src/chain/presentation/agents/agent_launcher.dart';
import 'package:agentctl/src/chain/presentation/agents/lessons.dart';
import 'package:agentctl/src/chain/presentation/report/github_reporter.dart';
import 'package:agentctl/src/chain/presentation/run/committer.dart';
import 'package:agentctl/src/chain/presentation/run/run_access.dart';
import 'package:agentctl/src/chain/presentation/run/run_records.dart';
import 'package:agentctl/src/chain/presentation/run/run_support.dart';
import 'package:agentctl/src/core/failure_bridge.dart';
import 'package:agentctl/src/feature/domain/stack.dart';
import 'package:agentctl/src/github/domain/repositories/git_hub_repository_interface.dart';
import 'package:agentctl/src/plan/domain/entities/step.dart';
import 'package:agentctl/src/plan/domain/spec.dart'
    show Chain, frontmatterNumber;
import 'package:agentctl/src/plan/domain/spec_docs.dart'
    show setFrontmatterStatus, setFrontmatterValue;
import 'package:agentctl/src/plan/domain/spec_text.dart';
import 'package:agentctl/src/reporting/domain/estimates.dart';
import 'package:agentctl/src/reporting/domain/run_notes.dart';
import 'package:agentctl/src/workspace/domain/clock.dart';
import 'package:agentctl/src/workspace/domain/repo.dart';
import 'package:agentctl/src/workspace/domain/state_file.dart';
import 'package:agentctl/src/workspace/domain/trailers.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:injectable/injectable.dart';

// quality-ignore: dependency-fan-out — the wrap-up sequence records lessons, actuals, run notes and the pull request, and each step of it uses one of the collaborators
@LazySingleton(scope: 'run')
class WrapUp with RunAccess {
  WrapUp({
    required this.ctx,
    required this.store,
    required this.ws,
    required this.paths,
    required this.repo,
    required this.ledger,
    required this.github,
    required this.status,
    required this.clock,
    required this.agents,
    required this.committer,
    required this.support,
    required this.records,
    required this.reporter,
    required this.lessons,
  });

  @override
  final RunContext ctx;
  @override
  final RunStateStore store;
  final Workspace ws;
  final StatePaths paths;
  final Repo repo;
  final Ledger ledger;
  final GitHubRepositoryInterface github;
  final StatusFile status;
  final Clock clock;
  final AgentLauncher agents;
  final Committer committer;
  final RunSupport support;
  final RunRecords records;
  final GitHubReporter reporter;
  final Lessons lessons;

  Future<void> wrapUp() async {
    final bool last = await everyChainReady(github, plan, except: chainNumber);
    if (has('wrapup')) {
      await _finishOnGitHub(last: last);
      return;
    }
    log('▶ wrap-up');
    support.markGatePhase('wrapup');
    final String added = await lessons.appendLessons();
    lessonsAdded = added;
    ws.write(plan.requirements, progressFor(ws.read(plan.requirements)));
    if (last) {
      await _recordActuals();
    }
    _writeRunNotes();
    await committer.commitPhase(
      subject: 'docs($topic): chain $tag wrap-up',
      body: added.isEmpty ? '' : 'Lessons:\n$added',
      trailers: trailersFor('wrapup'),
      scope: CommitScope(
        allowed: (String path) =>
            path == plan.requirements ||
            path.startsWith(lessonsDir) ||
            path.startsWith('${runsDir(plan.dir)}/'),
      ),
    );
    await _finishOnGitHub(last: last);
  }

  Future<void> _finishOnGitHub({required bool last}) async {
    status.update(chain: tag, state: 'github');
    if (pr != null) {
      await reporter.syncGitHub(
        'ready for review',
        narrative: await narrative(),
      );
      await github.markReady(pr!.number).orThrow();
    }
    await support.display('the feature PR', () async {
      if (last) {
        await finishStack(ws, plan, github, board: board);
      }
      await reporter.refreshFeaturePr();
    });
    appendLine(
      historyPath,
      jsonEncode(<String, Object>{
        'topic': topic,
        'chain': tag,
        'tokens': ledger.usage.total,
        'cost_usd': ledger.costUsd,
      }),
      files: ws.files,
    );
    log('✔ chain $tag ready for review: ${pr?.url ?? branch}');
    log(
      '  tokens ${ledger.usage.total} · list cost \$${ledger.costUsd.toStringAsFixed(2)}',
    );
  }

  void _writeRunNotes() {
    final String dir = runsDir(plan.dir);
    final List<RunFailure> failures = failuresIn(
      ledger.rows(),
      topic: topic,
      chain: tag,
    );
    final DateTime finished = clock.now();
    ws.write(
      '$dir/chain-$tag.md',
      chainRunNote(
        topic: topic,
        chain: tag,
        finished: finished,
        ledger: ledger,
        report: ChainRunReport(
          costTable: costReport(repo.templates, ledger, started, finished),
          failures: failures,
          review: records.reviewTallies(),
          gateFailuresPath: gateFailuresPath(plan.dir),
        ),
      ),
    );
    ws.files.delete(ws.abs('$dir/chain-$tag'), recursive: true);
    failureNotes(
      topic: topic,
      chain: tag,
      finished: finished,
      failures: failures,
    ).forEach(
      (String name, String text) => ws.write('$dir/chain-$tag/$name', text),
    );
    ws.write(
      '$dir/assets/chain-$tag.jsonl',
      ws.files.read(ledger.path).orThrow(),
    );
  }

  Future<void> _recordActuals() async {
    final String doc = ws.read(plan.requirements);
    final DateTime? start = await featureStartedAt(repo, topic);
    final double? steps = frontmatterNumber(doc, 'planned_steps');
    if (start == null || steps == null) {
      return;
    }
    final Actuals actual = actualsFor(
      start: start,
      end: clock.now(),
      plannedSteps: steps.round(),
    );
    ws.write(
      plan.requirements,
      setFrontmatterValue(
        setFrontmatterValue(doc, 'actual_days', '${actual.days}'),
        'steps_per_day_actual',
        '${actual.stepsPerDay}',
      ),
    );
  }

  String progressFor(String doc) {
    final String rows = <String>[
      '| Chain | What | Status | Steps | Updated |',
      '| --- | --- | --- | --- | --- |',
      for (final Chain c in plan.chains)
        '| ${c.tag} | ${titleOfChain(c)} | ${c.number < chainNumber
            ? 'Done'
            : c.number == chainNumber
            ? 'Ready for review'
            : 'Pending'} | ${c.steps.length} | ${c.number == chainNumber ? support.date() : '—'} |',
    ].join('\n');
    String out = doc.replaceFirstMapped(
      RegExp(
        '(<!-- progress:start -->).*?(<!-- progress:end -->)',
        dotAll: true,
      ),
      (Match m) => '${m[1]}\n$rows\n${m[2]}',
    );
    out = out.replaceFirstMapped(
      RegExp(r'^(\|\s*\*\*Last updated\*\*\s*\|).*$', multiLine: true),
      (Match m) => '${m[1]} ${support.date()} |',
    );
    out = out.replaceFirstMapped(
      RegExp(r'^(\|\s*\*\*Status\*\*\s*\|).*$', multiLine: true),
      (Match m) => '${m[1]} In progress |',
    );
    return setFrontmatterStatus(out, 'In progress');
  }

  Future<String> narrative() async {
    final String summary = <String>[
      for (final TrailerCommit c in commits.where(
        (TrailerCommit c) => c.phase == 'done',
      ))
        '- ${c.subject}',
    ].join('\n');
    final AgentOutcome o = await agents.runFixed(
      key: 'wrapup/narrative',
      role: role('scribe'),
      brief: sections(<(String, String)>[
        (
          '',
          'Write the "what changed and why" paragraph (3–6 sentences, plain '
              'prose, no headings) for the PR of chain $tag of **$topic**, '
              '${titleOfChain(chain)}, from the data below only.',
        ),
        ('Steps completed', summary),
        (
          'Steps (titles)',
          chain.steps.map((Step s) => '- ${s.id} ${s.title}').join('\n'),
        ),
      ]),
    );
    return '${o.structured?['text'] ?? ''}'.trim();
  }
}
