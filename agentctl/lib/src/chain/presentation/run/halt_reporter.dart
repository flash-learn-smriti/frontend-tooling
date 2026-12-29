import 'dart:io';

import 'package:agentctl/src/chain/domain/entities/run_context.dart';
import 'package:agentctl/src/chain/domain/entities/run_state.dart';
import 'package:agentctl/src/chain/domain/halt_memory.dart';
import 'package:agentctl/src/chain/domain/ledger.dart';
import 'package:agentctl/src/chain/domain/pr_body.dart';
import 'package:agentctl/src/chain/domain/state_paths.dart';
import 'package:agentctl/src/chain/domain/status_file.dart';
import 'package:agentctl/src/chain/presentation/report/github_reporter.dart';
import 'package:agentctl/src/chain/presentation/run/run_access.dart';
import 'package:agentctl/src/chain/presentation/run/run_records.dart';
import 'package:agentctl/src/chain/presentation/run/run_support.dart';
import 'package:agentctl/src/core/failure_bridge.dart';
import 'package:agentctl/src/core/infra_failure.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/github/domain/repositories/git_hub_repository_interface.dart';
import 'package:agentctl/src/plan/domain/spec.dart';
import 'package:agentctl/src/reporting/domain/run_notes.dart';
import 'package:agentctl/src/workspace/domain/clock.dart';
import 'package:agentctl/src/workspace/domain/repo.dart';
import 'package:agentctl/src/workspace/domain/state_file.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:injectable/injectable.dart';

// quality-ignore: dependency-fan-out — the halt reporter writes the halt record, run note and pull request comment, and each sink needs its own collaborator
@LazySingleton(scope: 'run')
class HaltReporter with RunAccess {
  HaltReporter({
    required this.ctx,
    required this.store,
    required this.ws,
    required this.paths,
    required this.repo,
    required this.ledger,
    required this.github,
    required this.status,
    required this.clock,
    required this.support,
    required this.records,
    required this.reporter,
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
  final RunSupport support;
  final RunRecords records;
  final GitHubReporter reporter;

  Halt infraHalt(InfraFailure e) => Halt(
    where,
    e.what.startsWith('gh ') ? 'GitHub unreachable' : 'network unreachable',
    details:
        '`${e.what}` kept failing for ${budgets.infraRetryMinutes} minutes: '
        '${e.lastError}',
    infra: true,
  );

  Halt crashHalt(Object error, StackTrace stack) {
    String? crashLog;
    try {
      final String stamp = clock.now().toUtc().toIso8601String().replaceAll(
        ':',
        '-',
      );
      crashLog = '${paths.dir}/crash-$stamp.log';
      ws.files.writeAtomic(
        crashLog,
        '${error.runtimeType}: $error\n\n$stack\n',
      );
    } on GateError catch (_) {}
    return Halt(
      where,
      'orchestrator error: ${error.runtimeType}: $error',
      details: crashLog == null ? '' : 'Stack trace: `$crashLog`',
      infra: true,
    );
  }

  void recordInterrupt() {
    if (interruptRecorded) {
      return;
    }
    interruptRecorded = true;
    ledger.record(LedgerRow.interrupted(key: currentKey));
    status.update(chain: tag, state: 'interrupted');
  }

  Future<void> reportHalt(Halt h) async {
    String report;
    try {
      report = repo.templates.render(
        h.infra ? 'halt-report-infra' : 'halt-report',
        <String, String>{
          'where': h.where,
          'reason': h.reason,
          'details': h.details,
          'branch': branch,
          'worktree': ws.root,
          'topic': topic,
          'chain': tag,
          'step': h.step.isEmpty ? '<CC-SS>' : h.step,
          'ledger': paths.ledger(tag),
        },
      );
    } on Object catch (_) {
      report =
          '## ⛔ Chain run halted\n\n**Where:** ${h.where}\n'
          '**Why:** ${h.reason}\n\n${h.details}\n';
    }
    log('⛔ halted at ${h.where}: ${h.reason}');
    stdout.writeln(report);
    await support.quiet('the halt record', () {
      ledger.record(
        LedgerRow.halt(
          where: h.where,
          reason: h.reason,
          step: h.step,
          infra: h.infra,
        ),
      );
    });
    if (!h.infra) {
      await support.quiet('the in-progress record', () {
        InProgress.clear(paths.inProgress, files: ws.files);
      });
      await support.quiet('the halt memory', () async {
        final HaltState state = await HaltState.read(ws, repo, chain, where);
        HaltRecord(
          key: where,
          where: h.where,
          reason: h.reason,
          head: state.head,
          tree: state.tree,
          plan: state.plan,
          report: report,
          exhausted: h.exhausted,
          overridable: h.overridable,
        ).save(paths.halt(tag), files: ws.files);
      });
    }
    await support.quiet('the status file', () {
      status.update(chain: tag, state: 'github');
    });
    final List<LedgerRow> rows = ledger.rows();
    await support.quiet('the run note', () {
      final DateTime now = clock.now();
      writeAtomic(
        paths.runNote(tag),
        chainRunNote(
          topic: topic,
          chain: tag,
          finished: now,
          ledger: ledger,
          report: ChainRunReport(
            costTable: costReport(repo.templates, ledger, started, now),
            failures: failuresIn(rows, topic: topic, chain: tag),
            review: records.reviewTallies(),
            gateFailuresPath: gateFailuresPath(Plan.dirOf(topic)),
          ),
        ),
        files: ws.files,
      );
    });
    if (pr != null) {
      await support.display(
        'the halt report',
        () => github
            .commentPr(pr!.number, '$report\n\n${haltTelemetry(rows)}')
            .orThrow(),
      );
      await support.quiet(
        'the PR',
        () => reporter.syncGitHub('halted at ${h.where}'),
      );
    }
    await support.quiet('the status file', () {
      status.update(chain: tag, state: 'halted');
    });
  }
}
