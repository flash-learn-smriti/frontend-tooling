import 'dart:convert';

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
import 'package:agentctl/src/plan/domain/spec.dart' show frontmatterNumber;
import 'package:agentctl/src/plan/domain/spec_docs.dart'
    show setFrontmatterStatus, setFrontmatterValue;
import 'package:agentctl/src/plan/domain/spec_text.dart';
import 'package:agentctl/src/reporting/domain/estimates.dart';
import 'package:agentctl/src/reporting/domain/run_notes.dart';
import 'package:agentctl/src/workspace/domain/clock.dart';
import 'package:agentctl/src/workspace/domain/repo.dart';
import 'package:agentctl/src/workspace/domain/state_file.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:injectable/injectable.dart';

/// The end of a chain run: lessons, progress and run notes committed, the
/// PR marked ready and the feature PR refreshed.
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
    final last = await everyChainReady(github, plan, except: chainNumber);
    if (has('wrapup')) {
      await _finishOnGitHub(last: last);
      return;
    }
    log('▶ wrap-up');
    support.markGatePhase('wrapup');
    // Lessons first: their agents run while docs/ still matches HEAD.
    final added = await lessons.appendLessons();
    lessonsAdded = added;
    ws.write(plan.requirements, progressFor(ws.read(plan.requirements)));
    if (last) await _recordActuals();
    _writeRunNotes();
    await committer.commitPhase(
      subject: 'docs($topic): chain $tag wrap-up',
      body: added.isEmpty ? '' : 'Lessons:\n$added',
      trailers: trailersFor('wrapup'),
      scope: CommitScope(
        allowed: (path) =>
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
    // After markReady: the feature PR's chain list shows this PR as ready.
    await support.display('the feature PR', () async {
      if (last) await finishStack(ws, plan, github, board: board);
      await reporter.refreshFeaturePr();
    });
    appendLine(
      historyPath,
      jsonEncode({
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

  /// The chain's cost note and one note per failure, under `runs/`, from
  /// the ledger of every run of this chain.
  void _writeRunNotes() {
    final dir = runsDir(plan.dir);
    final failures = failuresIn(ledger.rows(), topic: topic, chain: tag);
    final finished = clock.now();
    ws.write(
      '$dir/chain-$tag.md',
      chainRunNote(
        topic: topic,
        chain: tag,
        finished: finished,
        ledger: ledger,
        costTable: costReport(repo.templates, ledger, started, finished),
        failures: failures,
        review: records.reviewTallies(),
        now: finished,
      ),
    );
    ws.files.delete(ws.abs('$dir/chain-$tag'), recursive: true);
    failureNotes(
      topic: topic,
      chain: tag,
      finished: finished,
      failures: failures,
    ).forEach((name, text) => ws.write('$dir/chain-$tag/$name', text));
    // The raw ledger outlives the state dir `feature-finish` deletes: per-run
    // context and tool counts are what budget tuning reads.
    ws.write(
      '$dir/assets/chain-$tag.jsonl',
      ws.files.read(ledger.path).orThrow(),
    );
  }

  /// `actual_days` and `steps_per_day_actual` into requirements.md, measured
  /// from the feature's first start commit to now. Nothing without a start
  /// commit (a chain run by hand has none) or a planned step count.
  Future<void> _recordActuals() async {
    final doc = ws.read(plan.requirements);
    final start = await featureStartedAt(repo, topic);
    final steps = frontmatterNumber(doc, 'planned_steps');
    if (start == null || steps == null) return;
    final actual = actualsFor(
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

  /// requirements.md with this chain marked ready and earlier chains done.
  String progressFor(String doc) {
    final rows = [
      '| Chain | What | Status | Steps | Updated |',
      '| --- | --- | --- | --- | --- |',
      for (final c in plan.chains)
        '| ${c.tag} | ${titleOfChain(c)} | '
            '${c.number < chainNumber
                ? 'Done'
                : c.number == chainNumber
                ? 'Ready for review'
                : 'Pending'} | '
            '${c.steps.length} | ${c.number == chainNumber ? support.date() : '—'} |',
    ].join('\n');
    var out = doc.replaceFirstMapped(
      RegExp(
        r'(<!-- progress:start -->).*?(<!-- progress:end -->)',
        dotAll: true,
      ),
      (m) => '${m[1]}\n$rows\n${m[2]}',
    );
    out = out.replaceFirstMapped(
      RegExp(r'^(\|\s*\*\*Last updated\*\*\s*\|).*$', multiLine: true),
      (m) => '${m[1]} ${support.date()} |',
    );
    out = out.replaceFirstMapped(
      RegExp(r'^(\|\s*\*\*Status\*\*\s*\|).*$', multiLine: true),
      (m) => '${m[1]} In progress |',
    );
    return setFrontmatterStatus(out, 'In progress');
  }

  Future<String> narrative() async {
    final summary = [
      for (final c in commits.where((c) => c.phase == 'done')) '- ${c.subject}',
    ].join('\n');
    final o = await agents.runFixed(
      key: 'wrapup/narrative',
      role: role('scribe'),
      brief: sections([
        (
          '',
          'Write the "what changed and why" paragraph (3–6 sentences, plain '
              'prose, no headings) for the PR of chain $tag of **$topic**, '
              '${titleOfChain(chain)}, from the data below only.',
        ),
        ('Steps completed', summary),
        (
          'Steps (titles)',
          chain.steps.map((s) => '- ${s.id} ${s.title}').join('\n'),
        ),
      ]),
    );
    return '${o.structured?['text'] ?? ''}'.trim();
  }
}
