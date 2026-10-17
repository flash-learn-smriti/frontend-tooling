/// `agentctl run-chain <topic> <NN>`: one autonomous chain run. Code decides
/// every transition; agents only write code, tests and findings. Git trailers
/// record each phase boundary, so re-running the same command resumes.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:path/path.dart' as p;

import '../commands/deps.dart';
import '../commands/orchestrator_gates.dart' show humanOnlyFailures;
import '../commands/plan_check.dart';
import '../commands/snap.dart' show isGoldenImage;
import '../commands/spec_docs.dart'
    show setFrontmatterStatus, setFrontmatterValue;
import '../config.dart' show BoardStatus, Budgets, LadderConfig;
import '../core/failure_bridge.dart';
import '../estimates.dart';
import '../gates/domain/sandbox_launcher.dart';
import '../result.dart';
import '../shell.dart';
import '../spec.dart';
import '../workspace.dart';
import '../workspace/data/io_file_store.dart';
import '../workspace/domain/clock.dart';
import '../workspace/domain/file_store.dart';
import '../workspace/domain/repositories/git_repository_interface.dart';
import 'agentctl_codegen.dart';
import 'board.dart';
import 'briefs.dart';
import 'claude.dart';
import 'entry.dart' show commonEnv;
import 'gate_override.dart';
import 'gate_runner.dart';
import 'github.dart';
import 'halt_memory.dart';
import 'ledger.dart';
import 'paths.dart';
import 'pr_body.dart';
import 'repo.dart';
import 'retry.dart';
import 'roles.dart';
import 'run_notes.dart';
import 'run_stats.dart';
import 'sdk_manifest.dart';
import 'stack.dart';
import 'state_file.dart';
import 'status.dart';
import 'supervisor.dart' show Interrupted, Supervisor;
import 'tracking.dart';
import 'trailers.dart';
import 'trusted_root.dart';

typedef Log = void Function(String line);

/// A review finding that survived (or didn't) its skeptic.
class Finding {
  Finding(
    this.id,
    this.data, {
    this.refuted = false,
    this.skeptic = '',
    this.challenged = false,
    this.source = '',
    this.deferred = false,
    this.deferReason = '',
    this.replied = false,
  });

  factory Finding.fromJson(Map<String, Object?> j) => Finding(
    '${j['id']}',
    (j['data']! as Map).cast<String, Object?>(),
    refuted: j['refuted'] == true,
    skeptic: '${j['skeptic'] ?? ''}',
    challenged: j['challenged'] != false,
    source: '${j['source'] ?? ''}',
    deferred: j['deferred'] == true,
    deferReason: '${j['defer_reason'] ?? ''}',
    replied: j['replied'] == true,
  );

  final String id;
  final Map<String, Object?> data;
  bool refuted;
  String skeptic;

  /// Whether its skeptic has run; the state is saved after every agent, so a
  /// halt mid-review loses nothing already paid for.
  bool challenged;

  /// The reviewer run it came from: the step id (spec) or `B1`… (quality). A
  /// finding saved without one is challenged alone.
  final String source;

  /// The fixer could not fix it by the review's last rung: it stays on the PR
  /// for the human reviewer, with [deferReason].
  bool deferred;
  String deferReason;

  /// Whether the "not fixed" reply is on the PR.
  bool replied;

  String get title => '${data['title']}';
  String get file => '${data['file']}';
  int get line => (data['line'] as num?)?.toInt() ?? 1;
  String get category => '${data['category']}';
  String get package => '${data['package'] ?? ''}';
  bool get isCorrectness => category == 'correctness' || category == 'spec';

  /// A defect in a test (a vacuous property, a weak generator): no new test
  /// can fail on it.
  bool get inTest => file.contains('/test/') || file.startsWith('test/');

  /// A hand-written `lib/` file: its fix must come with a test.
  bool get inLib => file.contains('/lib/') || file.startsWith('lib/');

  /// The test names and file paths whose deletion or renaming is the fix.
  List<String> get removeTests => [
    for (final t in (data['remove_tests'] as List?) ?? const [])
      if ('$t'.trim().isNotEmpty) '$t'.trim(),
  ];

  Map<String, Object?> toJson() => {
    'id': id,
    'data': data,
    'refuted': refuted,
    'skeptic': skeptic,
    'challenged': challenged,
    'source': source,
    'deferred': deferred,
    'defer_reason': deferReason,
    'replied': replied,
  };
}

class ReviewState {
  ReviewState(
    this.findings, {
    this.posted = false,
    this.complete = false,
    List<String>? reviewed,
  }) : reviewed = reviewed ?? [];

  /// A file from before per-step reviews holds a finished review.
  factory ReviewState.fromJson(Map<String, Object?> j) => ReviewState(
    [
      for (final f in (j['findings']! as List).cast<Map<String, Object?>>())
        Finding.fromJson(f),
    ],
    posted: j['posted'] == true,
    complete: j['complete'] != false,
    reviewed: [...?(j['reviewed'] as List?)?.cast<String>()],
  );

  final List<Finding> findings;
  bool posted;

  /// Every reviewer has returned; [reviewed] lists the steps that have.
  bool complete;
  final List<String> reviewed;

  void addFindings(String prefix, AgentOutcome o, String source) {
    for (final f
        in ((o.structured?['findings'] as List?) ?? const [])
            .cast<Map<String, Object?>>()) {
      findings.add(Finding('$prefix${findings.length + 1}', f, source: source));
    }
  }

  Iterable<Finding> get confirmed => findings.where((f) => !f.refuted);

  /// Confirmed findings left to the human reviewer.
  Iterable<Finding> get deferred => confirmed.where((f) => f.deferred);

  Map<String, Object?> toJson() => {
    'posted': posted,
    'complete': complete,
    'reviewed': reviewed,
    'findings': [for (final f in findings) f.toJson()],
  };
}

/// [sizes] (file → diff characters) in review batches of at most [limit]
/// characters: files grouped by package, a package kept whole when it fits
/// the current batch, split by file when it is larger than a batch.
List<List<String>> reviewBatches(Map<String, int> sizes, {required int limit}) {
  final byPackage = <String, List<String>>{};
  for (final f in sizes.keys) {
    byPackage.putIfAbsent(Workspace.owningPackage(f) ?? '', () => []).add(f);
  }
  final batches = <List<String>>[];
  var current = <String>[];
  var size = 0;
  void add(List<String> files, int n) {
    if (current.isNotEmpty && size + n > limit) {
      batches.add(current);
      current = [];
      size = 0;
    }
    current.addAll(files);
    size += n;
  }

  for (final package in byPackage.keys.toList()..sort()) {
    final files = byPackage[package]!..sort();
    final total = files.fold(0, (n, f) => n + sizes[f]!);
    if (total <= limit) {
      add(files, total);
    } else {
      for (final f in files) {
        add([f], sizes[f]!);
      }
    }
  }
  if (current.isNotEmpty) batches.add(current);
  return batches;
}

class LadderResult {
  LadderResult(this.rung, {this.dispute});

  /// The rung that passed (0: the gate passed before any agent ran).
  final int rung;

  /// Set when an arbitrated role disputed a test instead of finishing.
  final AgentOutcome? dispute;

  bool get passed => dispute == null;
}

/// Whether [path] is where a fixer or a phase commit may change files; with
/// [selfHosting] that includes `tool/agentctl`.
bool inAnyPackage(String path, {bool selfHosting = false}) =>
    path == 'pubspec.lock' ||
    path.startsWith('packages/') ||
    path.startsWith('apps/') ||
    (selfHosting && path.startsWith('tool/agentctl/'));

class ChainRun {
  ChainRun({
    required this.ws,
    required this.topic,
    required this.chainNumber,
    required this.paths,
    required this.github,
    required this.git,
    required this.launcher,
    required this.repo,
    required this.ledger,
    required this.infra,
    this.board,
    required this.runner,
    required this.gates,
    required this.sdk,
    required this.log,
    required this.clock,
    Future<void> Function()? resolveDependencies,
    Future<List<String>> Function()? checkSdk,
    String? historyPath,
    this.budgets = const Budgets(),
    this.ladderConfig = const LadderConfig(),
    StatusFile? status,
    this.supervisor,
    this.retry = false,
    this.gateOverride,
    this.selfHosting = false,
    this.root,
  }) : historyPath = historyPath ?? StatePaths.history(),
       _started = clock.now(),
       status =
           status ??
           StatusFile(
             paths.status,
             clock: clock,
             onWrite: () => InProgress.refresh(
               paths.inProgress,
               clock.now(),
               files: ws.files,
             ),
           ) {
    this.resolveDependencies = resolveDependencies ?? _pubGet;
    this.checkSdk = checkSdk ?? () => verifySdk(ws.shell, sdk);
  }

  final Workspace ws;
  final String topic;
  final int chainNumber;
  final StatePaths paths;
  final GitHub github;
  final GitRepositoryInterface git;
  final SandboxLauncher launcher;

  /// `self_hosting` of the requirements at `HEAD` when the run started.
  final bool selfHosting;

  /// Where the run reads agentctl's prompts and templates from; null reads
  /// the worktree.
  final TrustedRoot? root;

  /// Null without a config: no board writes.
  final Board? board;
  final AgentRunner runner;
  final Gates gates;
  final String sdk;
  final Log log;
  final Clock clock;

  /// Set when an interrupt ends the run: what then fails is the interrupt's
  /// doing, not a halt to report.
  final Supervisor? supervisor;

  /// `gh`, `git fetch`, `git push` and `pub get` retry an outage under this.
  final InfraRetry infra;
  final Repo repo;
  final Ledger ledger;

  /// Reads a file of agentctl's own (prompt, template) from the trusted root.
  String _readAgentctl(String rel) => (root?.read ?? ws.read)(rel);

  /// What `agentctl status` shows; the agent's stream keeps it fresh.
  final StatusFile status;

  /// `--retry`: run again although the halt memory says nothing changed.
  final bool retry;

  /// `--override`: the one gate verdict a human replaces, checked against the
  /// halt on record in [preflight] and spent by [runGate].
  final GateOverride? gateOverride;
  GateOverride? _override;

  /// The reason of an override [runGate] spent, until the phase commit
  /// carries it as `Agent-Override`.
  String? _overrideReason;

  /// The last agent run of the ladder in progress, for a halt report.
  AgentOutcome? _lastAgent;

  /// The unit a retried halt was about, until its ladder takes it up.
  String? _retryUnit;

  /// Whether that halt had spent the whole ladder.
  bool _retryExhausted = false;

  /// A halt memory was found and no longer applies: preflight deletes it
  /// once the run is going.
  bool _haltStale = false;

  /// The unit of work last started, for the interrupt record.
  String _key = '';
  bool _interruptRecorded = false;

  /// `flutter pub get` outside the sandbox, so sandboxed gates resolve offline.
  late final Future<void> Function() resolveDependencies;

  /// The SDK executables that differ from their manifest ([verifySdk]).
  late final Future<List<String>> Function() checkSdk;

  /// Finished chains' token totals, for the budget.
  final String historyPath;

  /// Per-run and per-phase limits.
  final Budgets budgets;

  /// The rungs, and where each ladder role starts and stops.
  final LadderConfig ladderConfig;

  late final Plan plan;
  late final Chain chain;
  String get tag => chainNumber.toString().padLeft(2, '0');
  String get featBranch => featureBranch(topic);
  String get branch => chainBranch(topic, tag);

  /// What the chain branches from and its PR targets; `preflight` moves both
  /// onto the previous chain's branch while that chain is unmerged.
  late String baseRef = 'origin/$featBranch';
  late String prBase = featBranch;

  List<TrailerCommit> commits = [];
  PullRequest? pr;
  Issue? chainIssue;

  /// What the PR sits on and the feature PR, for its body.
  String stackLine = '';
  int? featureIssue;
  final DateTime _started;
  String lessonsAdded = '';

  // ---------------------------------------------------------------- state

  bool has(String phase, {String? step, String? review, String? finding}) =>
      commits.any(
        (c) =>
            c.chain == tag &&
            c.phase == phase &&
            (step == null || c.step == step) &&
            (review == null || c.review == review) &&
            (finding == null || c.finding == finding),
      );

  TrailerCommit? lastFor(String step) =>
      commits.where((c) => c.step == step).lastOrNull;

  Future<void> refreshCommits() async {
    final base = await git.out(['merge-base', 'HEAD', baseRef]).orThrow();
    commits = await repo.commitsSince(base);
  }

  Future<String> chainBase() =>
      git.out(['merge-base', 'HEAD', baseRef]).orThrow();

  /// The first unit of work not yet recorded by a commit.
  String nextUnit() {
    for (final s in chain.steps) {
      if (has('done', step: s.id)) continue;
      if (_hasRed(s) && !has('red', step: s.id)) return '${s.id}/red';
      if (s.tdd != 'characterize' && !has('green', step: s.id)) {
        return '${s.id}/green';
      }
      if (s.goldens.isNotEmpty && !has('snap', step: s.id)) {
        return '${s.id}/snap';
      }
      if (!has('polish', step: s.id)) return '${s.id}/polish';
      return '${s.id}/check';
    }
    if (!has('chain-gate')) return 'chain-gate';
    for (final stage in ['spec', 'quality']) {
      if (!has('review', review: stage)) return 'review/$stage';
    }
    if (!has('wrapup')) return 'wrapup';
    return 'finished';
  }

  Map<String, String> trailersFor(
    String phase, {
    String step = '',
    String review = '',
    String finding = '',
    int rung = 0,
  }) => {
    'Topic': topic,
    'Chain': tag,
    'Step': step,
    'Phase': phase,
    'Review': review,
    'Finding': finding,
    if (rung > 0) 'Rung': '$rung',
  };

  // -------------------------------------------------------------- the run

  /// Exit code asking the caller to start agentctl again: preflight's switch
  /// or restack changed the agentctl code this process already runs.
  static const restartCode = 75;

  /// Exit code of a run that stopped on the network, GitHub or an orchestrator
  /// error, not on the work: re-running it unchanged is right.
  static const infraCode = 3;

  /// Brackets the run on the ledger, so active time is the sum of the spans
  /// and halted time the gaps between them. A kill leaves no `run_end`.
  Future<int> run() async {
    await _quiet(
      'the run record',
      () => ledger.record(const LedgerRow.runStart()),
    );
    int? exit;
    try {
      return exit = await _run();
    } finally {
      await _quiet(
        'the run record',
        () => ledger.record(LedgerRow.runEnd(exit: exit)),
      );
    }
  }

  Future<int> _run() async {
    var preflighted = false;
    try {
      reconcileLedger();
      if (!await preflight()) return restartCode;
      preflighted = true;
      if (ws.files.exists(paths.needsSync)) await syncGitHub('running');
      for (final s in chain.steps) {
        await runStep(s);
      }
      await runChainGate();
      await runBench();
      await runReview('spec');
      await runReview('quality');
      await wrapUp();
      status.update(chain: tag, state: 'finished');
      return 0;
    } on Halt catch (h) {
      await reportHalt(h);
      return 1;
    } on _HaltRepeated {
      return 1;
    } on Interrupted {
      rethrow;
    } on InfraFailure catch (e) {
      if (_interrupted) rethrow;
      await reportHalt(_infraHalt(e));
      return infraCode;
    } on GateError catch (e) {
      // Before the PR exists there is nothing to report on: the caller says
      // what to fix.
      if (_interrupted || !preflighted) rethrow;
      await reportHalt(Halt(_where, e.message));
      return 1;
    } on Object catch (e, st) {
      if (_interrupted) rethrow;
      await reportHalt(_crashHalt(e, st));
      return infraCode;
    }
  }

  bool get _interrupted => supervisor?.stopping ?? false;

  /// The unit of work last started, for a halt no code named a place for.
  String get _where => _key.isEmpty ? 'preflight' : _key;

  Halt _infraHalt(InfraFailure e) => Halt(
    _where,
    e.what.startsWith('gh ') ? 'GitHub unreachable' : 'network unreachable',
    details:
        '`${e.what}` kept failing for ${budgets.infraRetryMinutes} minutes: '
        '${e.lastError}',
    infra: true,
  );

  /// An exception no code expected: the stack trace goes to a file beside the
  /// ledger, and the run reports it like an infrastructure halt.
  Halt _crashHalt(Object error, StackTrace stack) {
    String? where;
    try {
      final stamp = clock.now().toUtc().toIso8601String().replaceAll(':', '-');
      where = '${paths.dir}/crash-$stamp.log';
      // A failed write is ignored: the report still carries the error.
      ws.files.writeAtomic(where, '${error.runtimeType}: $error\n\n$stack\n');
    } on GateError {
      // The report still carries the error.
    }
    return Halt(
      _where,
      'orchestrator error: ${error.runtimeType}: $error',
      details: where == null ? '' : 'Stack trace: `$where`',
      infra: true,
    );
  }

  /// An interrupt ended the run: leaves `current.json` for the resume and
  /// writes the ledger and status records, once.
  void recordInterrupt() {
    if (_interruptRecorded) return;
    _interruptRecorded = true;
    ledger.record(LedgerRow.interrupted(key: _key));
    status.update(chain: tag, state: 'interrupted');
  }

  // ------------------------------------------------------------ preflight

  /// Whether [branch] already carries step commits of this chain.
  Future<bool> _hasStepCommits() async {
    for (final ref in [branch, 'origin/$branch']) {
      final exists = await git.run([
        'rev-parse',
        '--verify',
        '--quiet',
        ref,
      ]).orThrow();
      if (!exists.ok) continue;
      final commits = parseLog(
        await git.out([
          'log',
          '--format=%H%x1f%s%x1f%B%x1e',
          'origin/$featBranch..$ref',
        ]).orThrow(),
      );
      if (commits.any((c) => c.chain == tag && (c.step ?? '').isNotEmpty)) {
        return true;
      }
    }
    return false;
  }

  /// False when agentctl must restart before the chain can run.
  Future<bool> preflight() async {
    plan = Plan.load(ws, topic);
    final issues = planIssues(ws, plan, budgets: budgets);
    if (issues.isNotEmpty) {
      throw GateError(
        'plan-check failed:\n${issues.take(20).map((i) => '  $i').join('\n')}',
      );
    }
    chain = plan.chain(chainNumber);
    if (chain.isHuman) {
      throw GateError('chain $tag is run by hand — follow its step files');
    }
    await _checkHaltMemory();
    await board?.ensureReady().orThrow();
    paths.ensure();

    final current = await git.branch().orThrow();
    final record = InProgress.load(paths.inProgress, files: ws.files);
    final dirty = await repo.pending();
    // feature-run ends chain N on its branch and starts N+1 from there.
    final onChainBranch = RegExp('^${RegExp.escape(featBranch)}--\\d+\$')
        .hasMatch(current);
    if (current != featBranch &&
        current != branch &&
        !(onChainBranch && dirty.isEmpty)) {
      throw GateError(
        'on "$current": run the chain from the feature worktree, on '
        '$featBranch or $branch',
      );
    }
    if (dirty.isNotEmpty &&
        (record == null || record.chain != tag) &&
        _retryUnit == null &&
        _override == null) {
      throw GateError(
        'uncommitted changes and no interrupted phase to resume:\n'
        '${dirty.take(15).map((c) => '  $c').join('\n')}\n'
        'Commit them with an "Agent-Phase: human" trailer (see the halt '
        'report template) or discard them.',
      );
    }

    log('▶ preflight  $topic chain $tag (${chain.name})');
    final agentctl = (selfHosting ? root?.ref : null) ?? await _agentctlCode();
    await repo.fetch();
    featureIssue = featureIssueNumber(ws.read(plan.requirements));

    // A chain that has started gets no merges mid-run: they would land
    // lower-chain lines in a step's diff. They wait for the next restack.
    final started =
        (record != null && record.chain == tag) ||
        dirty.isNotEmpty ||
        await _hasStepCommits();
    // The stack's PRs, asked for once: restack, the previous chain, the
    // feature PR and this chain's own PR are all read from it.
    final stackPrs = await github.findPrs(headPrefix: featBranch).orThrow();
    for (final line in await restack(
      ws,
      topic,
      plan,
      github,
      prs: stackPrs,
      running: started ? branch : null,
      board: board,
      repo: repo,
    )) {
      log('  $line');
    }

    if (chainNumber > 1) {
      final prevTag = (chainNumber - 1).toString().padLeft(2, '0');
      final prev = stackPrs[chainBranch(topic, prevTag)];
      final stack = stackBase(topic, tag, prev);
      baseRef = stack.baseRef;
      prBase = stack.prBase;
      if (prev != null && !prev.merged) {
        stackLine = 'Stacked on chain $prevTag #${prev.number}';
      }
    }
    final featurePr = switch (stackPrs[featBranch]) {
      final pr? when pr.base == 'dev' => pr,
      _ => null,
    };
    stackLine = [
      if (stackLine.isEmpty) 'Targets `$prBase`' else stackLine,
      if (featurePr != null) 'feature PR #${featurePr.number}',
    ].join(' · ');

    if (current != branch) {
      if (await git.branchExists(branch).orThrow()) {
        await git.out(['switch', branch]).orThrow();
      } else if (await repo.remoteBranchExists(branch)) {
        await git.out(['switch', '--track', 'origin/$branch']).orThrow();
      } else {
        await git.out(['switch', '-c', branch, baseRef]).orThrow();
      }
    }
    if (!await repo.isAncestor(baseRef, 'HEAD')) {
      if (started) {
        log('  $branch is behind $baseRef; the next restack merges it');
      } else {
        log('  merging $baseRef into $branch');
        final outcome = await repo.merge(
          baseRef,
          message: 'Merge $baseRef into $branch',
        );
        if (outcome == MergeOutcome.conflict) {
          throw GateError(
            'merging $baseRef into $branch conflicts. Agents never resolve '
            'conflicts: merge by hand with an Agent-Phase: human commit, '
            'push, and re-run.',
          );
        }
      }
    }
    await refreshCommits();
    if (commits.isEmpty) {
      // GitHub won't open a PR without a commit between the branches.
      await repo.commit(
        subject: 'chore($topic): start chain $tag',
        body: '${titleOfChain(chain)}: ${chain.steps.length} steps.',
        trailers: trailersFor('start'),
        scope: CommitScope(allowed: (_) => false),
      );
      await refreshCommits();
    }
    await repo.push(branch);
    final after = await _agentctlCode();
    if (after != agentctl) {
      log(
        selfHosting
            ? '  the merge-base with origin/dev moved from $agentctl to $after; '
                  'restarting on a new trusted root'
            : '  agentctl changed on $baseRef; restarting it',
      );
      return false;
    }

    try {
      await _resolve('preflight');
    } on Halt catch (h) {
      // No PR to report on yet.
      throw GateError('${h.reason}:\n${h.details}');
    }
    chainIssue = await github
        .findIssue(chainIssueTitle(topic, tag, ''))
        .orThrow();
    pr =
        stackPrs[branch] ??
        await github
            .createPr(
              head: branch,
              base: prBase,
              title: '$topic · chain $tag: ${titleOfChain(chain)}',
              body: await renderBody('running'),
            )
            .orThrow();
    if (pr!.base != prBase &&
        pr!.base == await github.defaultBranch().orThrow()) {
      await _display(
        'the PR base',
        () => github.editPr(pr!.number, base: prBase).orThrow(),
      );
    }
    await _display(
      'the PR labels',
      () => github
          .editPr(
            pr!.number,
            addLabels: ['agent:running'],
            removeLabels: ['agent:halted', 'agent:ready'],
          )
          .orThrow(),
    );
    final feature = featureIssue;
    if (feature != null) {
      await _display('the feature card', () async {
        await board?.setStatus(feature, BoardStatus.inProgress).orThrow();
      });
    }
    final issue = chainIssue;
    if (issue != null) {
      await _display('the chain issue', () async {
        await linkPr(github, pr!, issue.number, base: prBase);
        await setCard(board, issue.number, BoardStatus.inProgress);
      });
    }
    if (_haltStale || _retryUnit != null || _override != null) {
      ws.files.delete(paths.halt(tag));
    }
    final next = nextUnit();
    if (record != null && record.chain == tag && !record.key.startsWith(next)) {
      throw GateError(
        'the interrupted phase is ${record.key} but the next unit of work is '
        '$next. Inspect the worktree, then delete ${paths.inProgress} to '
        'start $next fresh.',
      );
    }
    log(
      '  next: $next${record == null ? '' : ' (resuming ${record.role}, session ${record.session})'}',
    );
    return true;
  }

  /// Stops the run, before any network call, when it would repeat a halt: the
  /// head, the uncommitted tree and the plan are what the halt left. `--retry`
  /// runs on, and a halt over a spent ladder is then retried at its last rung.
  Future<void> _checkHaltMemory() async {
    final halt = HaltRecord.load(paths.halt(tag), log: log, files: ws.files);
    final wanted = gateOverride;
    if (wanted != null) {
      // The override is the change: it replaces the verdict the halt keeps
      // repeating, so the unchanged-halt stop does not apply.
      wanted.require(halt);
      _override = wanted;
      log('  overriding the ${wanted.key} gate once: ${wanted.reason}');
      return;
    }
    if (halt == null) return;
    final state = await HaltState.read(ws, repo, chain, halt.key);
    if (!halt.matches(state)) {
      _haltStale = true;
      return;
    }
    if (!retry) {
      log(halt.report);
      log(
        'nothing changed since this halt; fix it, or re-run with RETRY=1 '
        '(the halt is in ${paths.halt(tag)})',
      );
      throw const _HaltRepeated();
    }
    log('  retrying ${halt.where}: nothing changed since its halt');
    _retryUnit = halt.where;
    _retryExhausted = halt.exhausted;
  }

  /// Counts what a killed run spent. A launch with no agent record and a
  /// transcript is given one, `interrupted`, with the usage the transcript
  /// shows. Several launches of one session share a transcript, so each is
  /// charged what the session's earlier records did not cover.
  void reconcileLedger() {
    final rows = ledger.rows();
    final launched = {for (final r in rows.whereType<AgentRow>()) r.launch};
    final recorded = <String, Usage>{};
    for (final r in rows.whereType<AgentRow>()) {
      recorded[r.session] = (recorded[r.session] ?? const Usage()) + r.usage;
    }
    for (final r in rows.whereType<LaunchRow>()) {
      if (launched.contains(r.launch)) continue;
      final session = r.session;
      if (!ws.files.exists(paths.log(session))) continue;
      final parser = StreamParser(session);
      const LineSplitter()
          .convert(ws.files.read(paths.log(session)).orThrow())
          .forEach(parser.add);
      final seen = recorded[session] ?? const Usage();
      final streamed = parser.streamed;
      int over(int total, int counted) => total > counted ? total - counted : 0;
      final usage = Usage(
        input: over(streamed.input, seen.input),
        output: over(streamed.output, seen.output),
        cacheRead: over(streamed.cacheRead, seen.cacheRead),
        cacheWrite: over(streamed.cacheWrite, seen.cacheWrite),
      );
      ledger.record(
        LedgerRow.agent(
          reconciled: true,
          key: r.key,
          role: r.role,
          rung: r.rung,
          attempt: r.attempt,
          model: r.model,
          effort: r.effort,
          session: session,
          launch: r.launch,
          subtype: 'interrupted',
          usage: usage,
          costUsd: 0,
          calls: parser.calls,
        ),
      );
      launched.add(r.launch);
      recorded[session] = seen + usage;
    }
  }

  /// The committed agentctl code, as git tree entries; under self hosting the
  /// merge-base of `HEAD` with `origin/dev`, which names the trusted root.
  Future<String> _agentctlCode() => selfHosting
      ? git.out(['merge-base', 'HEAD', 'origin/dev']).orThrow()
      : git.out([
          'ls-tree',
          'HEAD',
          'tool/agentctl/lib',
          'tool/agentctl/bin',
          'tool/agentctl/pubspec.yaml',
        ]).orThrow();

  /// [resolveDependencies] runs the SDK outside any sandbox: only one that
  /// matches its manifest.
  Future<void> _resolve(String where) async {
    final changed = await checkSdk();
    if (changed.isNotEmpty) {
      throw Halt(
        where,
        sdkChangedReason,
        details: sdkChangedDetails(sdk, changed),
      );
    }
    await resolveDependencies();
  }

  Future<void> _pubGet() => infra.run('flutter pub get', () async {
    final r = await deps(ws, sdk: sdk, selfHosting: selfHosting);
    if (r.ok) return;
    final problems = r.data['problems'];
    if (problems is List) throw _dependencyHalt('dependencies', problems);
    throw GateError(
      'flutter pub get failed:\n${r.data['tail']}',
      transient: r.data['transient'] == true,
    );
  });

  /// A pubspec names a source agents may not add: a human decides, nothing
  /// fetches it.
  Halt _dependencyHalt(String where, List<Object?> problems) => Halt(
    where,
    'a pubspec declares a dependency source agents may not add',
    details: [for (final problem in problems) '- $problem'].join('\n'),
  );

  // ---------------------------------------------------------------- steps

  List<String> dirsOf(Step s) => [
    for (final n in s.packages)
      ws.packageDir(n) ?? (throw GateError('${s.path}: unknown package $n')),
  ];

  bool Function(String) inStep(Step s) {
    final dirs = dirsOf(s);
    return (path) =>
        path == 'pubspec.lock' || dirs.any((d) => path.startsWith('$d/'));
  }

  bool _inAnyPackage(String path) =>
      inAnyPackage(path, selfHosting: selfHosting);

  String scopeOf(Step s) {
    final m = RegExp(r'^\w+\(([^)]+)\)').firstMatch(s.commit);
    return m == null ? '' : '(${m[1]})';
  }

  /// `none` and `refactor` steps have no tests to pin first.
  static bool _hasRed(Step s) => s.tdd != 'none' && s.tdd != 'refactor';

  Future<void> runStep(Step s) async {
    if (has('done', step: s.id)) return;
    log('▶ ${s.id}  ${s.title}');
    var human = lastFor(s.id)?.phase == 'human';
    if (_hasRed(s) && !has('red', step: s.id)) {
      await phaseRed(s, gateFirst: human);
      human = false;
    }
    if (s.tdd != 'characterize' && !has('green', step: s.id)) {
      await phaseGreen(s, gateFirst: human);
      human = false;
    }
    if (s.goldens.isNotEmpty && !has('snap', step: s.id)) {
      await phaseSnap(s);
      human = false;
    }
    if (!has('polish', step: s.id)) {
      await phasePolish(s, gateFirst: human);
    }
    await phaseCheck(s);
  }

  Future<void> phaseRed(Step s, {bool gateFirst = false}) async {
    final characterize = s.tdd == 'characterize';
    final ctx = stepContext(ws, plan, s, role('test-writer'), budgets: budgets);
    final r = await climb(
      key: '${s.id}/red',
      role: role('test-writer'),
      inlined: ctx.inlined,
      gate: ['red', topic, s.id],
      phase: 'red',
      step: s.id,
      gateFirst: gateFirst,
      packages: dirsOf(s).join(' '),
      haltIf: characterize ? (g) => _characterizeHalt(s, g) : null,
      brief: (rung, failures, notes) => sections([
        (
          '',
          'You are the **test-writer** for step ${s.id} (red phase) of '
              '**$topic**, chain $tag.',
        ),
        (
          'Your task',
          characterize
              ? 'Write exactly the test cases the step lists, in the files it '
                    'names. They pin behaviour the code already has: write no '
                    'stubs and change no `lib/` file. Apply the step\'s '
                    '`pubspec.yaml` bullets (a dev dependency the tests need, '
                    'the version bump). A failing case is a **finding**: '
                    'don\'t change its generator, assertion or name to make it '
                    'pass — finish `done` and list it in `notes`.'
              : 'Write exactly the test cases the step lists, in the '
                    'files it names, plus the stubs in `stubs:` throwing '
                    "`UnimplementedError('tdd-stub')`, so the tests compile and "
                    'fail for the right reason. Never implement behaviour. '
                    'Apply the step\'s `pubspec.yaml` bullets (a dev dependency '
                    'the tests need, the version bump).',
        ),
        (
          'Ground rules',
          groundRules(
            worktree: ws.root,
            writes: true,
            selfCheck: characterize ? null : 'red $topic ${s.id}',
          ),
        ),
        ('', ctx.text),
        ('Previous attempts', failuresSection(failures)),
        ('Diagnosis of earlier failures', notes ?? ''),
      ]),
    );
    await commitPhase(
      subject: 'test${scopeOf(s)}: ${s.id} pin ${_lower(s.title)}',
      trailers: trailersFor('red', step: s.id, rung: r.rung),
      scope: CommitScope(allowed: inStep(s), allowDeletes: false),
    );
  }

  /// A characterize case that fails is a found bug, not something to retry.
  Halt? _characterizeHalt(Step s, GateOutcome g) {
    final failing = g.json['characterize_failing'];
    if (failing is! List || failing.isEmpty) return null;
    return Halt(
      '${s.id}/red',
      g.summary,
      details: [
        fenced(g.feedback, 'json'),
        if (g.report != null) 'Full report: `${g.report}`',
      ].join('\n\n'),
      step: s.id,
    );
  }

  Future<void> phaseGreen(Step s, {bool gateFirst = false}) async {
    String? ruling;
    int? startRung;
    var first = gateFirst;
    while (true) {
      final ctx = stepContext(
        ws,
        plan,
        s,
        role('implementer'),
        budgets: budgets,
      );
      final r = await climb(
        key: '${s.id}/green',
        role: role('implementer'),
        inlined: ctx.inlined,
        gate: ['green', topic, s.id],
        arbitrated: true,
        phase: 'green',
        step: s.id,
        gateFirst: first,
        startRung: startRung,
        packages: dirsOf(s).join(' '),
        brief: (rung, failures, notes) => sections([
          (
            '',
            'You are the **implementer** for step ${s.id} (green phase) of '
                '**$topic**, chain $tag.',
          ),
          (
            'Your task',
            s.tdd == 'none'
                ? 'Carry out every bullet of **Do**. This step has no red phase; '
                      'you may delete test files that only covered deleted code, '
                      'never edit one.'
                : s.tdd == 'refactor'
                ? 'Carry out every bullet of **Do**. This step has no red phase: '
                      'you may move and split code and test files as the step '
                      'says. Every test case keeps its exact name, and you '
                      'never change, weaken or delete an assertion. The '
                      '`verify:` commands must pass.'
                : 'The step\'s tests are committed and frozen. Make them pass '
                      'and finish every bullet of **Do**, without touching any test '
                      'file. Replace every `tdd-stub`.',
          ),
          (
            'Ground rules',
            groundRules(
              worktree: ws.root,
              writes: true,
              selfCheck: 'green $topic ${s.id}',
            ),
          ),
          ('Arbiter ruling on your test dispute', ruling ?? ''),
          ('', ctx.text),
          ('Previous attempts', failuresSection(failures)),
          ('Diagnosis of earlier failures', notes ?? ''),
        ]),
      );
      if (r.passed) {
        await commitPhase(
          subject: '${_type(s)}${scopeOf(s)}: ${s.id} green',
          trailers: trailersFor('green', step: s.id, rung: r.rung),
          scope: CommitScope(allowed: inStep(s)),
        );
        return;
      }
      final disputes = _disputes();
      final count = ((disputes[s.id] as List?)?.length ?? 0) + 1;
      final dispute =
          (r.dispute!.structured?['dispute'] as Map?)
              ?.cast<String, Object?>() ??
          {'claim': r.dispute!.text};
      if (count > budgets.disputesPerStep) {
        throw Halt(
          '${s.id} green',
          'test dispute $count in one step '
              '(`disputes_per_step: ${budgets.disputesPerStep}`)',
          details: [
            fenced(const JsonEncoder.withIndent('  ').convert(dispute), 'json'),
            agentReport(r.dispute),
          ].where((t) => t.isNotEmpty).join('\n\n'),
          step: s.id,
        );
      }
      final verdict = await arbitrate(s, dispute);
      ledger.record(
        LedgerRow.ruling(step: s.id, verdict: '${verdict['verdict']}'),
      );
      disputes[s.id] = [
        ...((disputes[s.id] as List?) ?? const []),
        {'dispute': dispute, 'ruling': verdict},
      ];
      _saveDisputes(disputes);
      final text =
          '**${verdict['verdict']}** (${verdict['authority']}): '
          '${verdict['reasoning']}\n\n${verdict['instructions']}';
      switch (verdict['verdict']) {
        case 'spec_wrong':
          await openSpecDefect(s, dispute, verdict);
          throw Halt(
            '${s.id} green',
            'the arbiter ruled the spec wrong; a spec-defect issue is open',
            details: text,
            step: s.id,
          );
        case 'test_wrong':
          await redFix(s, text);
          ruling = '$text\n\nThe test has been corrected accordingly.';
        default:
          ruling = text;
      }
      startRung = r.rung < 1 ? null : r.rung;
      first = false;
    }
  }

  Future<void> redFix(Step s, String ruling) async {
    final ctx = stepContext(ws, plan, s, role('test-writer'), budgets: budgets);
    final r = await climb(
      key: '${s.id}/green/red-fix',
      role: role('test-writer'),
      inlined: ctx.inlined,
      gate: ['red', topic, s.id, '--fix'],
      phase: 'red-fix',
      step: s.id,
      packages: dirsOf(s).join(' '),
      brief: (rung, failures, notes) => sections([
        (
          '',
          'You are the **test-writer** for step ${s.id} of **$topic**. The '
              'arbiter ruled one of your pinned tests wrong.',
        ),
        (
          'Your task',
          'Change only what the ruling says, only in test files. '
              'The implementer\'s work in `lib/` stays as it is.',
        ),
        ('Ruling', ruling),
        (
          'Ground rules',
          groundRules(
            worktree: ws.root,
            writes: true,
            selfCheck: 'red $topic ${s.id} --fix',
          ),
        ),
        ('', ctx.text),
        ('Previous attempts', failuresSection(failures)),
      ]),
    );
    await commitPhase(
      subject: 'test${scopeOf(s)}: ${s.id} correct a pinned test',
      trailers: trailersFor('red-fix', step: s.id, rung: r.rung),
      scope: CommitScope(allowed: inStep(s), include: (c) => c.isTest),
    );
  }

  Future<void> phasePolish(Step s, {bool gateFirst = false}) async {
    final key = '${s.id}/polish';
    final record = InProgress.load(paths.inProgress, files: ws.files);
    final verify = ['polish', topic, s.id, '--verify'];
    // Re-snapshot the tests only if the lint-fixer hasn't started editing.
    // Polish verifies in the same invocation when it leaves nothing to fix;
    // otherwise the verify gate runs after the lint-fixer.
    final GateOutcome v;
    if (record == null || record.key != key || record.role == 'gate') {
      _markGatePhase(key);
      v = await runGate(['polish', topic, s.id, '--then-verify'], key: key);
    } else {
      v = await runGate(verify, key: key);
    }
    var rung = 0;
    if (!v.ok) {
      final ctx = stepContext(
        ws,
        plan,
        s,
        role('lint-fixer'),
        budgets: budgets,
      );
      final r = await climb(
        key: key,
        role: role('lint-fixer'),
        inlined: ctx.inlined,
        gate: verify,
        phase: 'polish',
        step: s.id,
        prior: [v],
        packages: dirsOf(s).join(' '),
        brief: (rung, failures, notes) => sections([
          ('', 'You are the **lint-fixer** for step ${s.id} of **$topic**.'),
          (
            'Your task',
            '`dart format` and `dart fix` already ran. Clear the '
                'analyzer diagnostics and import-boundary violations below '
                'without changing behaviour or what any test asserts. Never add '
                '`// ignore:`.',
          ),
          (
            'Ground rules',
            groundRules(
              worktree: ws.root,
              writes: true,
              selfCheck: 'polish $topic ${s.id} --verify',
            ),
          ),
          ('What the gate reports', failuresSection(failures)),
          ('', ctx.text),
          ('Diagnosis of earlier failures', notes ?? ''),
        ]),
      );
      rung = r.rung;
    }
    await commitPhase(
      subject: 'style${scopeOf(s)}: ${s.id} polish',
      trailers: trailersFor('polish', step: s.id, rung: rung),
      scope: CommitScope(allowed: inStep(s)),
    );
  }

  /// Renders the step's declared goldens. No agent: whether the pixels are
  /// right is for the human merging the chain PR, and an unstable or
  /// undeclared golden needs a human's call, so a failure halts.
  Future<void> phaseSnap(Step s) async {
    _markGatePhase('${s.id}/snap');
    final g = await runGate(['snap', topic, s.id]);
    if (!g.ok) {
      throw Halt(
        '${s.id} snap',
        g.summary,
        details: fenced(g.feedback, 'json'),
        step: s.id,
      );
    }
    await commitPhase(
      subject: 'test${scopeOf(s)}: ${s.id} goldens',
      trailers: trailersFor('snap', step: s.id),
      scope: CommitScope(allowed: inStep(s)),
    );
  }

  /// Check findings only a human may resolve: a fix would commit outside the
  /// step's packages or touch a golden image outside snap.
  /// `lost_cases` and `weakened_tests` of a `tdd: refactor` step too: an agent
  /// may not decide that a case or an assertion can go.
  static const _humanOnlyCheck = [
    'outside_packages',
    'undeclared_images',
    'lost_cases',
    'weakened_tests',
  ];

  Future<void> phaseCheck(Step s) async {
    final key = '${s.id}/check';
    // Under self hosting the rules come from the trusted copy in the
    // read-only bin dir, never the worktree's config.yaml.
    final gate = [
      'check',
      topic,
      s.id,
      if (selfHosting) '--config=${p.join(paths.binDir, 'config.yaml')}',
    ];
    final record = InProgress.load(paths.inProgress, files: ws.files);
    GateOutcome? g;
    if (record == null || record.key != key || record.role == 'gate') {
      _markGatePhase(key);
      g = await runGate(gate, key: key);
      final humanOnly = [
        for (final k in _humanOnlyCheck)
          if ((g.json[k] as List?)?.isNotEmpty ?? false) k,
      ];
      if (g.broken || humanOnly.isNotEmpty) {
        throw Halt(
          '${s.id} check',
          g.summary,
          details: fenced(g.feedback, 'json'),
          step: s.id,
        );
      }
    }
    if (g == null || !g.ok) {
      final red = commits
          .where(
            (c) => c.step == s.id && (c.phase == 'red' || c.phase == 'red-fix'),
          )
          .lastOrNull;
      final ctx = stepContext(ws, plan, s, role('fixer'), budgets: budgets);
      final r = await climb(
        key: key,
        role: role('fixer'),
        inlined: ctx.inlined,
        gate: gate,
        phase: 'fix',
        step: s.id,
        prior: [?g],
        packages: dirsOf(s).join(' '),
        brief: (rung, failures, notes) => sections([
          (
            '',
            'You are the **fixer** for the check of step ${s.id} of '
                '**$topic**.',
          ),
          (
            'Your task',
            [
              "The step's check gate is red. Fix exactly what it reports, "
                  "inside the step's packages:",
              '- `forbidden`: rewrite the added lines so no `forbid:` or '
                  '`forbid_global:` pattern matches, keeping the behaviour. '
                  'Each pattern is a **Don\'t** of the step or of the project, '
                  'with its reason.',
              if (red != null)
                '- `missing_cases` / `test_drift`: the tests changed after the '
                    'red commit `${red.sha}`. Restore those test files from it '
                    '(`git show ${red.sha}:<path>`) and make the code pass '
                    'them. Never change a test to fit the code.'
              else
                '- `missing_cases`: add each listed case, named exactly as '
                    'planned, as one plain string literal.',
              '- `failing_cases` (a `tdd: refactor` step): a test the refactor '
                  'could have broken fails. Make the code pass it; never '
                  'change an assertion.',
              'Never delete a test, weaken an assertion or add `// ignore:`. '
                  'Keep the step\'s tests passing.',
            ].join('\n'),
          ),
          (
            'Ground rules',
            groundRules(
              worktree: ws.root,
              writes: true,
              selfCheck: 'check $topic ${s.id}',
            ),
          ),
          ('', ctx.text),
          ('What the gate reports', failuresSection(failures)),
          ('Diagnosis of earlier failures', notes ?? ''),
        ]),
      );
      await commitPhase(
        subject: 'fix${scopeOf(s)}: ${s.id} check',
        trailers: trailersFor('check-fix', step: s.id, rung: r.rung),
        scope: CommitScope(allowed: inStep(s)),
      );
    }
    await commitPhase(
      subject: s.commit,
      body: 'Step ${s.id}: ${s.title}',
      trailers: trailersFor('done', step: s.id),
      scope: CommitScope(allowed: inStep(s)),
    );
    await syncGitHub('running');
  }

  // ----------------------------------------------------------- chain gate

  Future<void> runChainGate() async {
    if (has('chain-gate')) return;
    log('▶ chain gate  whole chain diff');
    final gate = ['chain-gate', topic, tag, '--base=${await chainBase()}'];
    final rung = await _greenOrFix('chain-gate', gate, 'chain $tag');
    await commitPhase(
      subject: 'chore($topic): chain $tag green',
      trailers: trailersFor('chain-gate', rung: rung),
      scope: CommitScope(allowed: _inAnyPackage),
    );
  }

  /// Report-only benchmark medians for the PR body. Kept in the state dir, not
  /// committed: a timing is a fact about this machine, not about the code.
  Future<void> runBench() async {
    if (ws.files.exists(paths.bench(tag))) return;
    log('▶ bench  report-only timings');
    final g = await runGate(['bench', topic]);
    if (g.broken) return;
    writeAtomic(paths.bench(tag), jsonEncode(g.json), files: ws.files);
  }

  /// PNGs the chain's snap commits wrote, as links for the PR body.
  Future<List<String>> goldenLinks() async => [
    for (final path in {
      for (final c in commits.where((c) => c.phase == 'snap'))
        ...(await git.out([
          'diff-tree',
          '--no-commit-id',
          '--name-only',
          '-r',
          c.sha,
        ]).orThrow()).split('\n'),
    })
      if (path.endsWith('.png')) '[$path](${await blobUrl(path)})',
  ];

  /// Runs [gate]; while it's red, the fixer climbs the ladder. Returns the
  /// rung that got it green (0 when it already was).
  Future<int> _greenOrFix(String key, List<String> gate, String what) async {
    final record = InProgress.load(paths.inProgress, files: ws.files);
    GateOutcome? g;
    if (record == null || record.key != key || record.role == 'gate') {
      _markGatePhase(key);
      g = await runGate(gate, key: key);
      if (g.ok) return 0;
      final human = humanOnlyFailures(
        g.json['failing_packages'],
        selfHosting: selfHosting,
      );
      if (human.isNotEmpty) {
        throw Halt(
          _where,
          '${human.join(', ')} is red and no agent may write it here',
          details: fenced(g.feedback, 'json'),
        );
      }
    }
    var head = await git.head().orThrow();
    if (g != null && _onlyTestsFail(g)) {
      final rung = await _fixPackages(key, g, what);
      g = await runGate(gate, key: key);
      if (g.ok) return rung;
      head = await git.head().orThrow();
    }
    final r = await climb(
      key: key,
      role: role('fixer'),
      gate: gate,
      phase: 'fix',
      step: key,
      prior: [?g],
      brief: (rung, failures, notes) => sections([
        ('', 'You are the **fixer** for $what of **$topic**.'),
        (
          'Your task',
          'The workspace gate is red. Fix exactly what it reports '
              '(tests, lint, format, diff coverage). Minimal changes in the '
              "repository's conventions. You may add tests or strengthen "
              'assertions; never delete a test, weaken an assertion or add '
              '`// ignore:`. Coverage below 90 %: add tests for the uncovered '
              'lines listed. A failure this chain did not cause: say so in '
              '`notes` and leave it.',
        ),
        (
          'Ground rules',
          groundRules(
            worktree: ws.root,
            writes: true,
            selfCheck: 'quick $topic --since=$head',
          ),
        ),
        ('What the gate reports', failuresSection(failures)),
        ('Chain', 'Steps: `${chain.dir}/`. Plan: `${plan.dir}/plan.md`.'),
        ('Lessons from earlier chains', _lessons(role('fixer'))),
        ('Diagnosis of earlier failures', notes ?? ''),
      ]),
    );
    return r.rung;
  }

  /// Whether [g], a workspace gate, failed only on tests it could pin to
  /// packages.
  static bool _onlyTestsFail(GateOutcome g) {
    final checks = g.json['checks'];
    final failing = g.json['failing_packages'];
    return checks is Map &&
        failing is Map &&
        failing.isNotEmpty &&
        checks.entries.every((e) => e.value == true || e.key == 'test');
  }

  /// One fixer per package [g] names, each told only that package's failing
  /// tests: a scoped brief instead of one fixer facing the whole workspace.
  /// Returns the highest rung used.
  Future<int> _fixPackages(String key, GateOutcome g, String what) async {
    var top = 0;
    final failing = (g.json['failing_packages']! as Map)
        .cast<String, Object?>();
    for (final MapEntry(key: dir, value: tests) in failing.entries) {
      final head = await git.head().orThrow();
      final names = [...?(tests as List?)?.map((t) => '- $t')];
      final r = await climb(
        key: '$key/${dir.split('/').last}',
        role: role('fixer'),
        gate: ['quick', topic, '--since=$head'],
        phase: 'fix',
        step: key,
        packages: dir,
        brief: (rung, failures, notes) => sections([
          (
            '',
            'You are the **fixer** for $what of **$topic**: package `$dir`.',
          ),
          (
            'Your task',
            'The workspace gate is red in `$dir` only. Make its tests pass. '
                'The cause may be a change this chain made to a package `$dir` '
                'depends on: fix it where it is wrong. Minimal changes; never '
                'delete a test, weaken an assertion or add `// ignore:`. A '
                'failure this chain did not cause: say so in `notes` and leave '
                'it.',
          ),
          (
            'Failing tests',
            names.isEmpty
                ? 'None named: `$dir` failed to build. Run its tests to see why.'
                : names.join('\n'),
          ),
          (
            'Ground rules',
            groundRules(
              worktree: ws.root,
              writes: true,
              selfCheck: 'quick $topic --since=$head',
            ),
          ),
          ('Previous attempts', failuresSection(failures)),
          ('Lessons from earlier chains', _lessons(role('fixer'))),
          ('Diagnosis of earlier failures', notes ?? ''),
        ]),
      );
      top = max(top, r.rung);
    }
    return top;
  }

  // --------------------------------------------------------------- review

  Future<void> runReview(String stage) async {
    if (has('review', review: stage)) return;
    log('▶ review  $stage');
    void save(ReviewState state) => writeAtomic(
      paths.review(tag, stage),
      jsonEncode(state.toJson()),
      files: ws.files,
    );
    final state = _reviewState(stage) ?? ReviewState([]);
    if (!state.complete) await conductReview(stage, state, save);
    await challengeFindings(stage, state, save);
    if (!state.posted) {
      await postReview(stage, state);
      state.posted = true;
      save(state);
    }
    for (final f in state.confirmed) {
      if (_settled(stage, f)) {
        // A halt between the deferral's commit and its reply left the reply.
        if (f.deferred && !f.replied) await _replyDeferred(f, state, save);
        continue;
      }
      await fixFinding(stage, f, state, save);
    }
    var rung = 0;
    if (_fixedByCommit(stage)) {
      rung = await _greenOrFix('review/$stage/gate', [
        'chain-gate',
        topic,
        tag,
        '--base=${await chainBase()}',
      ], 'chain $tag after the $stage review fixes');
    }
    await commitPhase(
      subject: 'chore($topic): chain $tag $stage review',
      body:
          '${state.confirmed.length} confirmed, '
          '${state.findings.length - state.confirmed.length} refuted'
          '${state.deferred.isEmpty ? '' : ', ${state.deferred.length} deferred'}.',
      trailers: trailersFor('review', review: stage, rung: rung),
      scope: CommitScope(allowed: _inAnyPackage),
    );
    await syncGitHub('running');
  }

  /// Whether a commit already answers [f]: its fix, its deferral, or an
  /// operator's fix after a halt on it (the chain gate after the review
  /// verifies that one).
  bool _settled(String stage, Finding f) {
    if (has('review-fix', review: stage, finding: f.id) ||
        has('review-defer', review: stage, finding: f.id)) {
      return true;
    }
    if (lastFor('review/$stage/${f.id}')?.phase != 'human') return false;
    log('  finding ${f.id}: resolved by hand');
    return true;
  }

  /// Whether the review's fixes changed anything: a fix or a hand fix is on
  /// the branch. A review that only deferred has nothing for the chain gate
  /// to check.
  bool _fixedByCommit(String stage) => commits.any(
    (c) =>
        c.chain == tag &&
        ((c.phase == 'review-fix' && c.review == stage) ||
            (c.phase == 'human' &&
                (c.step ?? '').startsWith('review/$stage/'))),
  );

  /// The spec review runs once per step against that step's file and diff,
  /// skipping `characterize` steps (their code predates the chain); the
  /// quality review runs once over the chain. Progress is saved per reviewer.
  Future<void> conductReview(
    String stage,
    ReviewState state,
    void Function(ReviewState) save,
  ) async {
    if (stage == 'spec') {
      final steps = chain.steps;
      for (final s in steps) {
        if (s.tdd == 'characterize' || state.reviewed.contains(s.id)) continue;
        final own = commits.where((c) => c.chain == tag && c.step == s.id);
        if (own.isNotEmpty) {
          state.addFindings('S', await _reviewStep(s, steps, own), s.id);
        }
        state.reviewed.add(s.id);
        save(state);
      }
    } else {
      final reviewer = role('quality-reviewer');
      final base = await chainBase();
      final batches = await _qualityBatches(base);
      for (final (i, files) in batches.indexed) {
        final id = 'B${i + 1}';
        if (state.reviewed.contains(id)) continue;
        final packages = {
          for (final f in files)
            Workspace.owningPackage(f) ?? p.posix.dirname(f),
        };
        final o = await runFixed(
          key: 'review/$stage/$id',
          role: reviewer,
          brief: sections([
            (
              '',
              'You are the **${reviewer.name}** for chain $tag of **$topic**, '
                  'batch ${i + 1} of ${batches.length}.',
            ),
            (
              'What to review',
              'This batch of the chain diff, below: ${packages.join(', ')}. '
                  'Other batches go to other reviewers; open code outside it '
                  'only where a hunk needs it. Steps: `${chain.dir}/`. Plan: '
                  '`${plan.dir}/plan.md`.',
            ),
            ('The diff', await _diffOf(base, files)),
            ('Ground rules', groundRules(worktree: ws.root, writes: false)),
            ('Lessons from earlier chains', _lessons(reviewer)),
          ]),
        );
        state.addFindings('Q', o, id);
        state.reviewed.add(id);
        save(state);
      }
    }
    state.complete = true;
    save(state);
  }

  Future<AgentOutcome> _reviewStep(
    Step s,
    List<Step> steps,
    Iterable<TrailerCommit> own,
  ) async {
    final reviewer = role('spec-reviewer');
    final later = steps.skipWhile((o) => o.id != s.id).skip(1);
    final decisions = s.decisions.isEmpty
        ? ''
        : ' (this step: ${s.decisions.join(', ')})';
    return runFixed(
      key: 'review/spec/${s.id}',
      role: reviewer,
      brief: sections([
        (
          '',
          'You are the **${reviewer.name}** for step ${s.id} of chain $tag '
              'of **$topic**.',
        ),
        ('The step file', fenced(ws.read(s.path), 'markdown')),
        (
          "The step's diff",
          await _inlineDiff('${own.first.sha}^', own.last.sha),
        ),
        (
          'The spec',
          [
            'Decisions: `${plan.dir}/plan.md`$decisions. Requirements: '
                '`${plan.requirements}`. Read them for what the step file '
                'cites, not end to end.',
            if (later.isNotEmpty)
              "Later steps of this chain do what their files say; don't "
                  'report a gap one of them fills: '
                  '${[for (final o in later) '${o.id} ${o.title} (`${o.path}`)'].join('; ')}.',
          ].join('\n\n'),
        ),
        ('Ground rules', groundRules(worktree: ws.root, writes: false)),
        ('Lessons from earlier chains', _lessons(reviewer)),
      ]),
    );
  }

  /// Largest diff put in a review brief; above it the reviewer gets the
  /// stat and the command.
  static const _inlineLimit = 60000;

  /// Generated code and lockfiles, left out of an inlined diff.
  static const _notReviewed = [
    '**/*.g.dart',
    '**/*.freezed.dart',
    '**/*.config.dart',
    '**/*.module.dart',
    '**/*.mocks.dart',
    '**/*.gr.dart',
    '**/*.pb*.dart',
    '**/lib/l10n/**',
    '**/pubspec.lock',
    'pubspec.lock',
  ];

  /// Largest diff one quality reviewer gets inlined.
  static const _batchLimit = 40000;

  /// The chain's reviewed files since [base], in [reviewBatches].
  Future<List<List<String>>> _qualityBatches(String base) async {
    final excludes = [for (final g in _notReviewed) ':(exclude,glob)$g'];
    final names = await git.out([
      'diff',
      '--name-only',
      base,
      'HEAD',
      '--',
      '.',
      ...excludes,
    ]).orThrow();
    final sizes = <String, int>{};
    for (final f in names.split('\n')) {
      if (f.trim().isEmpty) continue;
      sizes[f] = (await git.out([
        'diff',
        base,
        'HEAD',
        '--',
        f,
      ]).orThrow()).length;
    }
    return reviewBatches(sizes, limit: _batchLimit);
  }

  /// `git diff [base] HEAD` of [files], fenced; cut at twice the batch limit
  /// (a single file larger than a batch).
  Future<String> _diffOf(String base, List<String> files) async {
    var diff = await git.out(['diff', base, 'HEAD', '--', ...files]).orThrow();
    if (diff.length > 2 * _batchLimit) {
      diff =
          '${diff.substring(0, 2 * _batchLimit)}\n… (cut; `git diff $base HEAD '
          '-- <file>` has the rest)';
    }
    return fenced(diff, 'diff');
  }

  /// `git diff [from] [to]` without [_notReviewed], fenced.
  Future<String> _inlineDiff(String from, String to) async {
    final args = [
      from,
      to,
      '--',
      '.',
      for (final g in _notReviewed) ':(exclude,glob)$g',
    ];
    final diff = await git.out(['diff', ...args]).orThrow();
    if (diff.length <= _inlineLimit) return fenced(diff, 'diff');
    final stat = await git.out(['diff', '--stat', ...args]).orThrow();
    return 'Too large to inline (${diff.length} characters); read it with '
        '`git diff $from $to`, file by file.\n\n${fenced(stat)}';
  }

  /// One skeptic per reviewer run for its findings not yet challenged (at most
  /// `Budgets.skepticBatch` each), saving after every launch. A finding saved
  /// without a [Finding.source] is challenged alone.
  Future<void> challengeFindings(
    String stage,
    ReviewState state,
    void Function(ReviewState) save,
  ) async {
    final pending = state.findings.where((f) => !f.challenged).toList();
    if (pending.isEmpty) return;
    final base = await chainBase();
    final groups = <String, List<Finding>>{};
    for (final f in pending) {
      groups.putIfAbsent(f.source.isEmpty ? f.id : f.source, () => []).add(f);
    }
    for (final MapEntry(key: unit, value: group) in groups.entries) {
      final source = group.first.source;
      final all = state.findings.where((f) => f.source == source).toList();
      final diff = source.isEmpty ? '' : await _unitDiff(stage, source, base);
      for (var i = 0; i < group.length; i += budgets.skepticBatch) {
        final chunk = group.skip(i).take(budgets.skepticBatch).toList();
        final n = source.isEmpty
            ? 0
            : all.indexOf(chunk.first) ~/ budgets.skepticBatch;
        final key = 'review/$stage/$unit-skeptic${n == 0 ? '' : '-${n + 1}'}';
        Future<void> ask(String key, List<Finding> findings) async {
          final o = await runFixed(
            key: key,
            role: role('skeptic'),
            brief: _skepticBrief(stage, findings, diff, base),
          );
          final byId = {for (final f in findings) f.id: f};
          for (final v
              in ((o.structured?['verdicts'] as List?) ?? const [])
                  .whereType<Map<String, Object?>>()) {
            final f = byId['${v['id']}'];
            if (f == null) {
              log('  $key: verdict for unknown finding ${v['id']} ignored');
            } else if (!f.challenged && v['refuted'] is bool) {
              _rule(stage, f, v['refuted']! as bool, '${v['reasoning'] ?? ''}');
            }
          }
          save(state);
        }

        await ask(key, chunk);
        var left = chunk.where((f) => !f.challenged).toList();
        if (left.isNotEmpty) {
          await ask('$key-retry', left);
          left = left.where((f) => !f.challenged).toList();
        }
        for (final f in left) {
          _rule(stage, f, false, 'no verdict returned');
        }
        save(state);
      }
    }
  }

  void _rule(String stage, Finding f, bool refuted, String reasoning) {
    f
      ..refuted = refuted
      ..skeptic = reasoning
      ..challenged = true;
    ledger.record(
      LedgerRow.verdict(
        stage: stage,
        id: f.id,
        refuted: refuted,
        source: f.source,
      ),
    );
  }

  String _skepticBrief(
    String stage,
    List<Finding> findings,
    String diff,
    String base,
  ) => sections([
    (
      '',
      'You are the **skeptic** for the ${findings.length == 1 ? 'finding' : 'findings'} '
          '${findings.map((f) => f.id).join(', ')} of the $stage review of '
          'chain $tag of **$topic**. Return one verdict per finding id.',
    ),
    (
      'The findings',
      fenced(
        const JsonEncoder.withIndent('  ').convert([
          for (final f in findings) {'id': f.id, ...f.data},
        ]),
        'json',
      ),
    ),
    (stage == 'spec' ? "The step's diff" : 'The diff', diff),
    (
      'Context',
      'Chain diff: `git diff $base..HEAD`. Plan Decisions: '
          '`${plan.dir}/plan.md`. Requirements: `${plan.requirements}`.',
    ),
    ('Ground rules', groundRules(worktree: ws.root, writes: false)),
  ]);

  /// The diff the reviewer of [source] got: a step's (spec) or a batch's
  /// (quality). Empty when it can't be told, the brief names the chain diff.
  Future<String> _unitDiff(String stage, String source, String base) async {
    if (stage == 'spec') {
      final own = commits.where((c) => c.chain == tag && c.step == source);
      if (own.isEmpty) return '';
      return _inlineDiff('${own.first.sha}^', own.last.sha);
    }
    final i = int.tryParse(source.substring(1));
    final batches = await _qualityBatches(base);
    if (i == null || i < 1 || i > batches.length) return '';
    return _diffOf(base, batches[i - 1]);
  }

  Future<void> postReview(String stage, ReviewState state) async {
    if (pr == null) return;
    final rows = [
      for (final f in state.findings)
        '| ${f.id} ${f.title} | ${f.category} | `${f.file}:${f.line}` | '
            '${f.refuted ? 'refuted' : 'to fix'} |',
    ].join('\n');
    final body = repo.templates.render('review-summary', {
      'stage': stage == 'spec' ? 'Spec-compliance' : 'Code-quality',
      'chain': tag,
      'summary': state.findings.isEmpty
          ? 'No findings.'
          : '${state.confirmed.length} finding(s) survived the skeptic and '
                'will be fixed in this run.',
      'rows': rows.isEmpty ? '| — | | | |' : rows,
      'refuted': [
        for (final f in state.findings.where((f) => f.refuted))
          '${f.id} (${f.skeptic.split('\n').first})',
      ].join('; '),
    });
    final confirmed = state.confirmed.toList();
    await github.review(pr!.number, body, [
      for (final f in confirmed) _findingComment(f),
    ]).orThrow();
    var missing = await _missingInline(confirmed);
    if (missing.isEmpty) return;
    log(
      '  ${missing.length} of ${confirmed.length} finding comments did not '
      'show on the PR; posting them again',
    );
    await github.review(
      pr!.number,
      'Finding comments that did not show up in the review above.',
      [for (final f in missing) _findingComment(f)],
    ).orThrow();
    missing = await _missingInline(missing);
    if (missing.isEmpty) return;
    await github
        .review(
          pr!.number,
          [
            'GitHub did not show these findings inline; they are listed here.',
            for (final f in missing)
              '---\n**`${f.file}:${f.line}`**\n\n${_findingComment(f).body}',
          ].join('\n\n'),
          const [],
        )
        .orThrow();
  }

  ReviewComment _findingComment(Finding f) => ReviewComment(
    f.file,
    f.line,
    repo.templates.render('review-finding', {
      'id': f.id,
      'category': f.category,
      'title': f.title,
      'body': '${f.data['body']}',
      'spec_ref': '${f.data['spec_ref'] ?? ''}',
      'skeptic': f.skeptic,
    }),
  );

  /// The [findings] whose comment is not among the PR's inline comments (each
  /// starts with `**<id> ·`). Empty when they can't be read: nothing is
  /// posted twice on a guess.
  Future<List<Finding>> _missingInline(List<Finding> findings) async {
    if (findings.isEmpty) return const [];
    List<String>? shown;
    await _display('the review comments', () async {
      shown = await github.reviewComments(pr!.number).orThrow();
    });
    final seen = shown;
    if (seen == null) return const [];
    return [
      for (final f in findings)
        if (!seen.any((c) => c.startsWith('**${f.id} ·'))) f,
    ];
  }

  /// One `fixer` run per confirmed finding, on the ladder up to
  /// `Budgets.reviewMaxRung`. A fix that is not there by then is deferred
  /// ([_defer]); only the ladder's own halts are, never a guard of the run.
  /// A correctness fix in `lib/` must come with a new test, and a finding
  /// that asks to delete or rename tests gets the gate to allow exactly those.
  Future<void> fixFinding(
    String stage,
    Finding f,
    ReviewState state,
    void Function(ReviewState) save,
  ) async {
    log('  finding ${f.id}: ${f.title}');
    final findingText = fenced(
      const JsonEncoder.withIndent('  ').convert(f.data),
      'json',
    );
    final pkg = f.package.isNotEmpty
        ? f.package
        : (Workspace.owningPackage(f.file) ?? '');
    final dir = pkg.isEmpty ? null : ws.packageDir(pkg);
    final needsTest = f.isCorrectness && f.inLib && dir != null;
    final removable = f.removeTests;
    final head = await git.head().orThrow();
    // Not a gate argument, so a fixer can't name its own exceptions.
    final allowFile = removable.isEmpty ? null : paths.allowRemoved(tag, f.id);
    if (allowFile != null) {
      writeAtomic(allowFile, jsonEncode(removable), files: ws.files);
    }
    final check = [
      'quick',
      topic,
      '--since=$head',
      if (needsTest) '--require-new-test=$dir',
    ];
    final selfCheck = check.join(' ');
    final LadderResult r;
    try {
      r = await climb(
        key: 'review/$stage/${f.id}-fix',
        role: role('fixer'),
        gate: [...check, if (allowFile != null) '--allow-removed=$allowFile'],
        phase: 'fix',
        step: 'review/$stage/${f.id}',
        maxRung: budgets.reviewMaxRung,
        diagnoseLast: false,
        brief: (rung, failures, notes) => sections([
          (
            '',
            'You are the **fixer** for review finding ${f.id} of chain $tag '
                'of **$topic**.',
          ),
          (
            'Your task',
            [
              "Fix exactly this finding, in the repository's conventions. "
                  'You may add tests or strengthen assertions; never delete or '
                  'weaken one',
              if (removable.isEmpty) '.' else ', except the ones named below.',
              if (needsTest)
                '\n\nAdd or strengthen a test that fails without your fix and '
                    'passes with it: the gate fails a fix that adds no test.',
            ].join(),
          ),
          if (removable.isNotEmpty)
            (
              'Tests to remove or rename',
              'The gate allows removing exactly these tests: '
                  '${removable.map((t) => '`$t`').join(', ')}. Your own `quick` '
                  'run cannot see that list and reports them as removed; that '
                  'is expected, nothing else may go.',
            ),
          ('The finding', findingText),
          (
            'Ground rules',
            groundRules(worktree: ws.root, writes: true, selfCheck: selfCheck),
          ),
          ('Previous attempts', failuresSection(failures)),
          ('Lessons from earlier chains', _lessons(role('fixer'))),
          ('Diagnosis of earlier failures', notes ?? ''),
        ]),
      );
    } on Halt catch (h) {
      if (!h.deferrable) rethrow;
      await _defer(stage, f, h, state, save);
      return;
    }
    await commitPhase(
      subject: 'fix($topic): review finding ${f.id}',
      body: f.title,
      trailers: trailersFor(
        'review-fix',
        review: stage,
        finding: f.id,
        rung: r.rung,
      ),
      scope: CommitScope(allowed: _inAnyPackage),
    );
  }

  /// Leaves [f] to the human reviewer: the attempt's work is discarded (only
  /// under `packages`, `apps` and `pubspec.lock`; ignored build output and the
  /// env files stay), an empty commit records it so a re-run on any machine
  /// does not try again, and the finding's PR comment says so.
  Future<void> _defer(
    String stage,
    Finding f,
    Halt h,
    ReviewState state,
    void Function(ReviewState) save,
  ) async {
    log('  finding ${f.id}: deferred to the reviewer — ${h.reason}');
    await _discardAttempt();
    await commitPhase(
      subject: 'chore($topic): defer review finding ${f.id}',
      body: '${f.title}\n\n${h.reason}',
      trailers: trailersFor('review-defer', review: stage, finding: f.id),
      scope: CommitScope(allowed: _inAnyPackage),
    );
    ledger.record(LedgerRow.deferred(stage: stage, id: f.id, reason: h.reason));
    f
      ..deferred = true
      ..deferReason = h.reason;
    save(state);
    await _ensureLabel('agent:deferred');
    await _replyDeferred(f, state, save);
  }

  /// Puts the tree back at the last commit, where an agent could have
  /// written: tracked files restored, untracked ones removed.
  Future<void> _discardAttempt() async {
    final tracked = (await git.out([
      'ls-tree',
      '--name-only',
      'HEAD',
      '--',
      'packages',
      'apps',
      'pubspec.lock',
    ]).orThrow()).split('\n').where((l) => l.trim().isNotEmpty).toList();
    if (tracked.isNotEmpty) {
      await git.out([
        'restore',
        '--staged',
        '--worktree',
        '--source=HEAD',
        '--',
        ...tracked,
      ]).orThrow();
    }
    await git.out(['clean', '-fd', '--', 'packages', 'apps']).orThrow();
  }

  /// The finding's inline comment gets a reply; a PR comment when it shows
  /// none. A GitHub that cannot be reached is the run's infrastructure halt,
  /// and the next run sends the reply; anything else is only logged, and the
  /// PR body's table still lists the finding.
  Future<void> _replyDeferred(
    Finding f,
    ReviewState state,
    void Function(ReviewState) save,
  ) async {
    final pr = this.pr;
    if (pr == null) return;
    try {
      await github
          .replyToFinding(
            pr.number,
            f.id,
            '**Not fixed by the agent** — ${f.deferReason}. Left for the reviewer.',
          )
          .orThrow();
    } on InfraFailure {
      rethrow;
    } on GateError catch (e) {
      log('  (could not reply on finding ${f.id}: ${e.message})');
      return;
    }
    f.replied = true;
    save(state);
  }

  Future<void> _ensureLabel(String label) async {
    final (color, description) = workflowLabels[label]!;
    await _display(
      'the $label label',
      () => github.ensureLabel(label, color, description).orThrow(),
    );
  }

  // --------------------------------------------------------------- wrap-up

  Future<void> wrapUp() async {
    final last = await everyChainReady(github, plan, except: chainNumber);
    if (has('wrapup')) {
      await _finishOnGitHub(last: last);
      return;
    }
    log('▶ wrap-up');
    _markGatePhase('wrapup');
    // Lessons first: their agents run while docs/ still matches HEAD.
    final added = await appendLessons();
    lessonsAdded = added;
    ws.write(plan.requirements, progressFor(ws.read(plan.requirements)));
    if (last) await _recordActuals();
    _writeRunNotes();
    await commitPhase(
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
      await syncGitHub('ready for review', narrative: await narrative());
      await github.markReady(pr!.number).orThrow();
    }
    // After markReady: the feature PR's chain list shows this PR as ready.
    await _display('the feature PR', () async {
      if (last) await finishStack(ws, plan, github, board: board);
      await refreshFeaturePr();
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
        costTable: costReport(repo.templates, ledger, _started, finished),
        failures: failures,
        review: _reviewTallies(),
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

  /// What each review stage raised and what became of it.
  Map<String, ReviewTally> _reviewTallies() => {
    for (final stage in ['spec', 'quality'])
      if (_reviewState(stage) case final r?)
        stage: ReviewTally(
          raised: r.findings.length,
          refuted: r.findings.where((f) => f.refuted).length,
          fixed: r.confirmed.length - r.deferred.length,
          deferred: r.deferred.length,
        ),
  };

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
            '${c.steps.length} | ${c.number == chainNumber ? _date() : '—'} |',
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
      (m) => '${m[1]} ${_date()} |',
    );
    out = out.replaceFirstMapped(
      RegExp(r'^(\|\s*\*\*Status\*\*\s*\|).*$', multiLine: true),
      (m) => '${m[1]} In progress |',
    );
    return setFrontmatterStatus(out, 'In progress');
  }

  String _date() => clock.now().toIso8601String().substring(0, 10);

  /// The lessons a brief for [r] carries: the newest that match its tags.
  String _lessons(Role r) =>
      lessonsFor(ws, r, tags: lessonTags(r), max: budgets.lessonsMax);

  /// Lessons from this chain's disputes, hard phases and confirmed findings,
  /// appended per audience. Returns the entries added. The files are written
  /// after the last agent ran: an agent launched over a modified `docs/`
  /// would halt the run as a protected-path change.
  Future<String> appendLessons() async {
    final disputes = _disputes();
    final hard = [
      for (final r in ledger.rows().whereType<PassRow>())
        if (r.rung >= 3)
          '${r.key} needed rung ${r.rung}: ${r.lastFailure ?? ''}',
    ];
    final findings = [
      for (final stage in ['spec', 'quality'])
        for (final f in _reviewState(stage)?.confirmed ?? const <Finding>[])
          '${f.id} ${f.category}: ${f.title} — ${f.data['body']}',
    ];
    if (disputes.isEmpty && hard.isEmpty && findings.isEmpty) return '';
    final o = await runFixed(
      key: 'wrapup/lessons',
      role: role('lesson-scribe'),
      brief: sections([
        (
          '',
          'Turn what went wrong in chain $tag of **$topic** into short, '
              'reusable lessons. One entry per distinct problem; skip anything '
              'specific to this feature that no future chain could reuse. '
              'Audience: `planner` (plan and step design), `test-writer`, '
              '`implementer` (also lint-fixer and fixer), `reviewer`. Tag '
              'each entry (see your prompt).',
        ),
        (
          'Test disputes and arbiter rulings',
          fenced(jsonEncode(disputes), 'json'),
        ),
        ('Phases that needed rung 3 or higher', hard.join('\n')),
        ('Confirmed review findings', findings.join('\n')),
      ]),
    );
    final entries = ((o.structured?['entries'] as List?) ?? const [])
        .cast<Map<String, Object?>>();
    final added = StringBuffer();
    final docs = <String, String>{};
    for (final e in entries) {
      final audience = '${e['audience']}';
      if (!lessonAudiences.contains(audience)) {
        final reason = 'unknown audience `$audience`';
        log('  lesson dropped: $reason — ${e['rule']}');
        ledger.record(LedgerRow.lessonDropped(reason: reason, entry: e));
        continue;
      }
      final lessonTag = '${e['tag']}';
      final line = repo.templates.render('lesson', {
        'date': _date(),
        'tag': lessonTagList.contains(lessonTag) ? lessonTag : 'general',
        'what': '${e['what_went_wrong']}',
        'rule': '${e['rule']}',
        'topic': topic,
        'chain': tag,
        'pr_url': pr?.url ?? '',
      }).trim();
      final path = lessonsPath(audience);
      final doc =
          docs[path] ??
          (ws.exists(path) ? ws.read(path) : '# Lessons: $audience\n');
      docs[path] = '${doc.trimRight()}\n$line\n';
      added.writeln('- $audience: ${e['rule']}');
    }
    // Every merge agent runs before the first write.
    final writes = <String, String>{};
    for (final audience in lessonAudiences) {
      final path = lessonsPath(audience);
      final doc = docs[path] ?? (ws.exists(path) ? ws.read(path) : null);
      if (doc == null) continue;
      final capped = await capLessons(doc);
      if (capped != doc || docs.containsKey(path)) writes[path] = capped;
    }
    writes.forEach(ws.write);
    return added.toString().trim();
  }

  /// [doc], a lessons file, kept near [cap] entries by merging duplicates.
  Future<String> capLessons(String doc, {int cap = lessonsFileCap}) async {
    final entries = [
      for (final l in doc.split('\n'))
        if (l.startsWith('- ')) l,
    ];
    if (entries.length <= cap) return doc;
    final o = await runFixed(
      key: 'wrapup/lessons-merge',
      role: role('scribe'),
      brief: sections([
        (
          '',
          'This lessons file has ${entries.length} entries; the cap is '
              '$cap. Merge duplicates and near-duplicates, keep the most general '
              'wording and every distinct rule, and return the new list as '
              'markdown bullet lines in `text` (keep the `- **date** · [tag] … '
              '**Rule:** …` format, newest date of a merged group; a merged '
              'group keeps one tag, the one most of its entries had).',
        ),
        ('Entries', entries.join('\n')),
      ]),
    );
    final merged = [
      for (final l in '${o.structured?['text'] ?? ''}'.split('\n'))
        if (l.startsWith('- ')) l,
    ];
    if (merged.isEmpty || merged.length >= entries.length) return doc;
    final head = doc
        .split('\n')
        .takeWhile((l) => !l.startsWith('- '))
        .join('\n');
    return '${head.trimRight()}\n${merged.join('\n')}\n';
  }

  Future<String> narrative() async {
    final summary = [
      for (final c in commits.where((c) => c.phase == 'done')) '- ${c.subject}',
    ].join('\n');
    final o = await runFixed(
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

  Future<void> refreshFeaturePr() => refreshFeaturePrChains(
    ws,
    plan,
    github,
    featureIssue,
    read: _readAgentctl,
  );

  // ----------------------------------------------------------------- halt

  /// Never throws: the report reaches stdout and the ledger first, and every
  /// GitHub write after them has its own try.
  Future<void> reportHalt(Halt h) async {
    String report;
    try {
      report = repo.templates.render(
        h.infra ? 'halt-report-infra' : 'halt-report',
        {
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
    await _quiet('the halt record', () {
      ledger.record(
        LedgerRow.halt(
          where: h.where,
          reason: h.reason,
          step: h.step,
          infra: h.infra,
        ),
      );
    });
    // A halt a human fixes ends the phase: a re-run after the fix starts from
    // its gate, not by resuming the agent that failed. An infrastructure halt
    // keeps the record, so the re-run resumes where it stopped.
    if (!h.infra) {
      await _quiet('the in-progress record', () {
        InProgress.clear(paths.inProgress, files: ws.files);
      });
      await _quiet('the halt memory', () async {
        final state = await HaltState.read(ws, repo, chain, _where);
        HaltRecord(
          key: _where,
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
    await _quiet('the status file', () {
      status.update(chain: tag, state: 'github');
    });
    final rows = ledger.rows();
    await _quiet('the run note', () {
      final now = clock.now();
      writeAtomic(
        paths.runNote(tag),
        chainRunNote(
          topic: topic,
          chain: tag,
          finished: now,
          ledger: ledger,
          costTable: costReport(repo.templates, ledger, _started, now),
          failures: failuresIn(rows, topic: topic, chain: tag),
          review: _reviewTallies(),
          now: now,
        ),
        files: ws.files,
      );
    });
    if (pr != null) {
      await _display(
        'the halt report',
        () => github
            .commentPr(pr!.number, '$report\n\n${haltTelemetry(rows)}')
            .orThrow(),
      );
      await _quiet('the PR', () => syncGitHub('halted at ${h.where}'));
    }
    await _quiet('the status file', () {
      status.update(chain: tag, state: 'halted');
    });
  }

  /// [body], with any failure only logged.
  Future<void> _quiet(String what, FutureOr<void> Function() body) async {
    try {
      await body();
    } on Object catch (e) {
      log('  (could not write $what: $e)');
    }
  }

  Future<void> openSpecDefect(
    Step s,
    Map<String, Object?> dispute,
    Map<String, Object?> verdict,
  ) async {
    final body = repo.templates.render('spec-defect-issue', {
      'step': s.id,
      'chain': tag,
      'topic': topic,
      'reasoning': '${verdict['reasoning']}',
      'authority': '${verdict['authority']}',
      'instructions': '${verdict['instructions']}',
      'test_file': '${dispute['test_file'] ?? ''}',
      'case': '${dispute['case'] ?? ''}',
      'claim': '${dispute['claim'] ?? ''}',
      'spec_quote': '${dispute['spec_quote'] ?? ''}',
      'step_url': await blobUrl(s.path),
      'plan_url': await blobUrl('${plan.dir}/plan.md'),
      'requirements_url': await blobUrl(plan.requirements),
      'pr_url': pr?.url ?? '',
    });
    final issue = await github
        .createIssue(
          title: '[$topic] Spec defect in ${s.id}: ${s.title}',
          body: body,
          labels: ['spec-defect'],
          assignMe: true,
        )
        .orThrow();
    if (featureIssue != null) {
      await github.addSubIssue(featureIssue!, issue.number).orThrow();
    }
    log('  spec-defect issue: ${issue.url}');
  }

  Future<String> blobUrl(String path) async {
    final remote = await git.out(['remote', 'get-url', 'origin']).orThrow();
    final m = RegExp(r'github\.com[:/]([^/]+)/(.+?)(\.git)?$')
        .firstMatch(remote);
    if (m == null) return path;
    return 'https://github.com/${m[1]}/${m[2]}/blob/$branch/$path';
  }

  // ------------------------------------------------------------- the ladder

  /// Where a non-arbitrated agent's dispute rides on its failed gate result.
  static const _disputeKey = 'agent_dispute';

  /// Runs [role] up the ladder until [gate] passes: `Budgets.attemptsPerRung`
  /// fresh sessions per rung, each told the latest failure and shown the work
  /// so far. Resumes an interrupted session for [key] first. [prior] failures
  /// are fed to rung 1.
  ///
  /// A `test_dispute` goes back to the caller when [arbitrated]; otherwise it
  /// is fed to the next rung, and a second dispute in a row halts: two agents
  /// agreeing the gate can't pass beats three more rungs and a diagnosis.
  ///
  /// [maxRung] stops this ladder earlier than its role's own last rung, and
  /// [diagnoseLast] false skips the Opus diagnosis before that last rung. A
  /// halt that is the ladder giving up is [Halt.deferrable]. [inlined] lists
  /// the files [brief] holds whole (see [StatePaths.writeBrief]).
  Future<LadderResult> climb({
    required String key,
    required Role role,
    required List<String> gate,
    required String phase,
    required String step,
    required String Function(
      int rung,
      List<GateOutcome> failures,
      String? notes,
    )
    brief,
    List<GateOutcome> prior = const [],
    bool gateFirst = false,
    int? startRung,
    String packages = '',
    bool arbitrated = false,
    Halt? Function(GateOutcome g)? haltIf,
    int? maxRung,
    bool diagnoseLast = true,
    List<String> inlined = const [],
  }) async {
    final failures = [...prior];
    var disputed = false;
    _lastAgent = null;
    final rungs = ladderConfig.rungs;
    // [maxRung] caps the role's own last rung for this ladder only. A ladder
    // that gives up is `deferrable`: its caller may leave the work undone.
    final lastRung = min(
      ladderConfig.maxRung(role.name),
      maxRung ?? rungs.length,
    );
    final firstRung = startRung ?? ladderConfig.startRung(role.name);

    /// Whether the next attempt moves up a rung: after a dispute or a
    /// blocked agent, more of the same model won't help.
    bool disputeOrClimb() {
      final dispute = failures.last.json[_disputeKey];
      if (dispute != null && disputed) {
        throw Halt(
          key,
          'two agents in a row dispute the gate',
          details: [
            '$dispute',
            'Last gate result:',
            fenced(failures.last.feedback, 'json'),
            agentReport(_lastAgent),
          ].where((t) => t.isNotEmpty).join('\n\n'),
          step: step,
          overridable: true,
          deferrable: true,
        );
      }
      disputed = dispute != null;
      return disputed || failures.last.json['agent_blocked'] != null;
    }

    /// The rung to continue at when the last failure is no news: identical
    /// to the previous attempt's, the rest of this model is skipped. A
    /// failure seen `Budgets.stuckAfter` times, or with no other model left
    /// to try, halts. Null when the attempt got somewhere else.
    int? noProgress(Rung rung) {
      final fingerprint = failures.last.fingerprint;
      final seen = failures.where((g) => g.fingerprint == fingerprint).length;
      final repeated =
          failures.length > 1 &&
          failures[failures.length - 2].fingerprint == fingerprint;
      if (!repeated && seen < budgets.stuckAfter) return null;
      final other = rungs
          .where(
            (r) =>
                r.number > rung.number &&
                r.number <= lastRung &&
                r.model != rung.model,
          )
          .firstOrNull;
      final halting = seen >= budgets.stuckAfter || other == null;
      ledger.record(
        LedgerRow.noProgress(
          key: key,
          rung: rung.number,
          fingerprint: fingerprint,
          action: halting ? 'halt' : 'skip',
        ),
      );
      if (halting) {
        throw Halt(
          key,
          'stuck: the gate failed the same way $seen times',
          details: [
            'Last gate result:',
            fenced(failures.last.feedback, 'json'),
            if (failures.last.report != null)
              'Full report: `${failures.last.report}`',
            agentReport(_lastAgent),
          ].where((t) => t.isNotEmpty).join('\n\n'),
          step: step,
          overridable: true,
          deferrable: true,
        );
      }
      log(
        '  $key: the gate failed the same way again; skipping to rung '
        '${other.number} (${other.model} ${other.effort})',
      );
      return other.number;
    }

    // A retried halt starts from the gate, for the failure and the work its
    // attempts left; a spent ladder goes straight to its last rung, once.
    final retried = _retryUnit == key;
    final lastRungOnly = retried && _retryExhausted;
    final overriding = _override?.key == key;
    if (retried) {
      _retryUnit = null;
      _retryExhausted = false;
    }
    gateFirst = gateFirst || retried || overriding;
    if (gateFirst) {
      log(
        retried
            ? '  $key: re-running the gate to retry the halt'
            : overriding
            ? '  $key: running the gate, which is overridden'
            : '  $key: re-running the gate after a human fix',
      );
      final g = await runGate(gate, key: key);
      if (g.ok) return LadderResult(0);
      final halt = haltIf?.call(g);
      if (halt != null) throw halt;
      failures.add(g);
    }
    var from = lastRungOnly ? lastRung : firstRung;
    final attemptsPerRung = lastRungOnly ? 1 : budgets.attemptsPerRung;
    var attempt = 0;
    final record = InProgress.load(paths.inProgress, files: ws.files);
    if (record != null && record.key == key && record.role == role.name) {
      final rung = rungs[min(record.rung, rungs.length) - 1];
      attempt = record.attempt;
      final AgentSpec resumed;
      if (_warm(record)) {
        log(
          '  $key: resuming ${role.name} (rung ${rung.number}) session ${record.session}',
        );
        resumed =
            _spec(
              role,
              rung,
              key,
              phase,
              step,
              record.session,
              packages,
              '',
            ).resumed(
              'You were interrupted. Continue your task exactly where you left off.',
            );
      } else {
        log(
          '  $key: session ${record.session} went quiet more than '
          '${budgets.resumeWithinMinutes} minutes ago; ${role.name} (rung '
          '${rung.number}) starts a fresh one',
        );
        final session = uuid();
        final text = [
          brief(rung.number, failures, null),
          await workSoFar(key),
        ].join('\n\n');
        paths.writeBrief(session, text, inlined);
        resumed = _freshSession(
          _spec(
            role,
            rung,
            key,
            phase,
            step,
            session,
            packages,
            '$text\n\n---\nWhen you are done, return your structured result.',
          ),
          'when the previous run ended',
        );
      }
      final r = await _attempt(
        resumed,
        key: key,
        rung: rung,
        attempt: attempt,
        gate: gate,
        step: step,
        failures: failures,
        arbitrated: arbitrated,
        haltIf: haltIf,
      );
      if (r != null) return r;
      disputeOrClimb();
      from = noProgress(rung) ?? record.rung + 1;
    }
    var number = from;
    while (number <= lastRung) {
      final rung = rungs[number - 1];
      // Only a ladder that got past its first rung has failures to diagnose.
      final notes =
          diagnoseLast &&
              rung.number == lastRung &&
              rung.number > firstRung &&
              failures.isNotEmpty &&
              !lastRungOnly
          ? await diagnose(key, failures)
          : null;
      var next = number + 1;
      for (var i = 0; i < attemptsPerRung; i++) {
        attempt++;
        final session = uuid();
        final text = [
          brief(rung.number, failures, notes),
          if (failures.isNotEmpty) await workSoFar(key),
        ].join('\n\n');
        paths.writeBrief(session, text, inlined);
        final spec = _spec(
          role,
          rung,
          key,
          phase,
          step,
          session,
          packages,
          '$text\n\n---\nWhen you are done, return your structured result.',
        );
        log(
          '  $key: ${role.name} rung ${rung.number} (${rung.model} '
          '${rung.effort}), attempt ${i + 1}/$attemptsPerRung',
        );
        final r = await _attempt(
          spec,
          key: key,
          rung: rung,
          attempt: attempt,
          gate: gate,
          step: step,
          failures: failures,
          arbitrated: arbitrated,
          haltIf: haltIf,
        );
        if (r != null) return r;
        final climbs = disputeOrClimb();
        final skipTo = noProgress(rung);
        if (skipTo != null) {
          next = skipTo;
          break;
        }
        if (climbs) break;
      }
      number = next;
    }
    throw Halt(
      key,
      'the gate still fails after the last rung (rung $lastRung)',
      exhausted: true,
      overridable: true,
      deferrable: true,
      details: [
        'Last gate result:',
        fenced(failures.last.feedback, 'json'),
        if (failures.last.report != null)
          'Full report: `${failures.last.report}`',
        agentReport(_lastAgent),
      ].where((t) => t.isNotEmpty).join('\n\n'),
      step: step,
    );
  }

  /// What an agent said it did and found, for a halt report: the gate's JSON
  /// shows what failed, and the agent often says why in plain words.
  static String agentReport(AgentOutcome? o) {
    final said = [
      for (final (label, key) in [('Summary', 'summary'), ('Notes', 'notes')])
        if (o?.structured?[key] case final String text when text.isNotEmpty)
          '**$label:** $text',
    ];
    return said.isEmpty
        ? ''
        : '### What the last agent reported\n\n${said.join('\n\n')}';
  }

  /// The step's uncommitted changes, for an attempt after a failed one: the
  /// diff against the last phase commit and the new files, capped.
  Future<String> workSoFar(String key, {int cap = 12000}) async {
    final stat = await git.out(['diff', '--stat', 'HEAD']).orThrow();
    final untracked = [
      for (final f in (await git.out([
        'ls-files',
        '--others',
        '--exclude-standard',
      ]).orThrow()).split('\n'))
        if (f.trim().isNotEmpty && !f.startsWith('.agent/')) f.trim(),
    ];
    if (stat.trim().isEmpty && untracked.isEmpty) {
      return '## Work so far\n\nNothing: earlier attempts at `$key` left no '
          'uncommitted change.';
    }
    final capped = capDiff(
      await git.out([
        'diff',
        '--src-prefix=a/',
        '--dst-prefix=b/',
        'HEAD',
      ]).orThrow(),
      cap,
    );
    return sections([
      (
        'Work so far',
        'Earlier attempts at `$key` left these changes, uncommitted. Start '
            'from them.',
      ),
      ('Changed files', fenced(stat)),
      ('New files', untracked.map((f) => '- `$f`').join('\n')),
      ('Diff', fenced(capped.text, 'diff')),
      if (capped.cut.isNotEmpty)
        (
          '',
          'The diff is cut at $cap characters. Not shown:\n'
              '${capped.cut.map((f) => '- `$f`').join('\n')}\n'
              'Read only those, with `git diff HEAD -- <file>`.',
        ),
    ]);
  }

  /// One fresh run and its gate. Null when the gate still fails (its result
  /// is added to [failures]).
  Future<LadderResult?> _attempt(
    AgentSpec spec, {
    required String key,
    required Rung rung,
    required int attempt,
    required List<String> gate,
    required String step,
    required List<GateOutcome> failures,
    bool arbitrated = false,
    Halt? Function(GateOutcome g)? haltIf,
  }) async {
    final o = await runAgent(
      spec,
      key: key,
      rung: rung.number,
      attempt: attempt,
    );
    _lastAgent = o;
    final disputes = o.status == 'test_dispute';
    if (disputes && arbitrated) {
      return LadderResult(rung.number, dispute: o);
    }
    // A run stopped at its token limit may still have finished the work.
    final g = await runGate(gate, key: key);
    if (g.ok) return _passed(key, rung.number, failures);
    final halt = haltIf?.call(g);
    if (halt != null) throw halt;
    if (g.broken) {
      throw Halt(
        key,
        'the gate could not run: ${g.summary}',
        details: tail(g.raw, 30),
        step: step,
      );
    }
    if (o.subtype == 'budget_exceeded') {
      final overruns = _runs(key).where((r) => r.subtype == 'budget_exceeded');
      if (overruns.length >= budgets.overruns) {
        throw _tooBig(
          key,
          step,
          '${overruns.length} runs went over the ${budgets.runTokens}-token '
          'run limit',
          g,
        );
      }
      g.json['agent_budget'] =
          'The previous attempt was stopped at its ${budgets.runTokens}-token '
          'limit before it finished.';
    }
    if (o.status == 'blocked') {
      g.json['agent_blocked'] = o.structured?['notes'] ?? o.text;
    }
    if (disputes) {
      g.json[_disputeKey] = [
        o.structured?['summary'],
        o.structured?['notes'],
      ].whereType<String>().join('\n\n');
    }
    failures.add(g);
    return null;
  }

  /// Ledger rows of the agent runs for [key].
  Iterable<AgentRow> _runs(String key) =>
      ledger.agentRows.where((r) => r.key == key);

  /// Tokens the runs for [key] processed so far.
  int _spent(String key) => _runs(key).fold(0, (sum, r) => sum + r.usage.total);

  /// A step whose phase can't finish inside its budget: a bigger model
  /// doesn't shrink it, a re-plan does.
  Halt _tooBig(String key, String step, String why, [GateOutcome? g]) => Halt(
    key,
    'step too big: $why',
    details: [
      'Split the step in its plan so each part fits the budget '
          '(`budgets:` in `tool/agentctl/config.yaml`), or raise the budget.',
      if (g != null) ...['Last gate result:', fenced(g.feedback, 'json')],
    ].join('\n\n'),
    step: step,
    deferrable: true,
  );

  LadderResult _passed(String key, int rung, List<GateOutcome> failures) {
    ledger.record(
      LedgerRow.pass(
        key: key,
        rung: rung,
        lastFailure: failures.isEmpty ? null : failures.last.summary,
      ),
    );
    return LadderResult(rung);
  }

  AgentSpec _spec(
    Role role,
    Rung rung,
    String key,
    String phase,
    String step,
    String session,
    String packages,
    String prompt, {
    bool resume = false,
  }) => AgentSpec(
    role: role.name,
    model: role.model ?? rung.model,
    effort: role.effort ?? rung.effort,
    maxTurns: role.onLadder ? budgets.maxTurns : role.maxTurns,
    tokenLimit: budgets.runTokens,
    sessionId: session,
    prompt: prompt,
    systemPrompt: budgets.systemPrompt == 'replace'
        ? '${_readAgentctl(basePromptFile)}\n\n'
              '${_readAgentctl(role.promptFile)}'
        : _readAgentctl(role.promptFile),
    replaceSystemPrompt: budgets.systemPrompt == 'replace',
    settingsFile: paths.settings(role.name),
    schema: role.schema,
    tools: role.tools,
    resume: resume,
    env: {
      'AGENT_ROLE': role.name,
      'AGENT_PHASE': phase,
      'AGENT_STEP': step,
      'AGENT_TDD': ?chain.steps.where((s) => s.id == step).firstOrNull?.tdd,
      'AGENT_KEY': key,
      'AGENT_PACKAGES': packages,
      'AGENT_CONTEXT_FILE': paths.brief(session),
      'AGENT_INLINED_FILE': paths.inlined(session),
    },
  );

  /// One run of a fixed-model role (reviewers, skeptic, arbiter, scribes).
  Future<AgentOutcome> runFixed({
    required String key,
    required Role role,
    required String brief,
    List<String> inlined = const [],
  }) async {
    final record = InProgress.load(paths.inProgress, files: ws.files);
    final interrupted =
        record != null && record.key == key && record.role == role.name;
    final resume = interrupted && _warm(record);
    final session = resume ? record.session : uuid();
    if (!resume) paths.writeBrief(session, brief, inlined);
    log('  $key: ${role.name} (${role.model} ${role.effort})');
    final launch = _spec(
      role,
      ladderConfig.rungs.first,
      key,
      role.name,
      key,
      session,
      '',
      resume
          ? 'You were interrupted. Continue your task exactly where you left off.'
          : '$brief\n\n---\nWhen you are done, return your structured result.',
      resume: resume,
    );
    // The roles run here only read, so there is no work to hand over.
    final spec = interrupted && !resume
        ? _freshSession(launch, 'when the previous run ended')
        : launch;
    final o = await runAgent(spec, key: key, rung: 0, attempt: 1);
    InProgress.clear(paths.inProgress, files: ws.files);
    if (o.structured == null) {
      throw Halt(
        key,
        '${role.name} returned no structured result (${o.subtype})',
        details: tail(o.text, 20),
        step: key,
      );
    }
    return o;
  }

  Future<Map<String, Object?>> arbitrate(
    Step s,
    Map<String, Object?> dispute,
  ) async {
    // The arbiter cannot run tests: what the disputed one does now comes
    // from the orchestrator's own run.
    final owned = [for (final t in s.tests) t.file];
    final named = '${dispute['test_file'] ?? ''}';
    final run = await runGate([
      't',
      ...owned.contains(named) ? [named] : owned,
    ], key: '${s.id}/green/arbiter');
    final ctx = stepContext(ws, plan, s, role('arbiter'), budgets: budgets);
    final o = await runFixed(
      key: '${s.id}/green/arbiter',
      role: role('arbiter'),
      inlined: ctx.inlined,
      brief: sections([
        (
          '',
          'You are the **arbiter** for a test dispute in step ${s.id} of '
              '**$topic**, chain $tag.',
        ),
        (
          'The dispute',
          fenced(const JsonEncoder.withIndent('  ').convert(dispute), 'json'),
        ),
        (
          'What the disputed test does now',
          fenced(
            const JsonEncoder.withIndent('  ')
                .convert(run.json..remove('gate')),
            'json',
          ),
        ),
        ('Ground rules', groundRules(worktree: ws.root, writes: false)),
        ('', ctx.text),
      ]),
    );
    log('  arbiter: ${o.structured!['verdict']}');
    return o.structured!;
  }

  /// The last rung's reviewer notes: a read-only Opus diagnosis of the
  /// rungs before it.
  Future<String> diagnose(String key, List<GateOutcome> failures) async {
    final o = await runFixed(
      key: '$key/diagnosis',
      role: role('diagnostician'),
      brief: sections([
        (
          '',
          'Four agents failed to get the `$key` gate of chain $tag of '
              '**$topic** green. Diagnose why, from the gate results below and '
              'the current worktree (`git diff`, the code, the tests). Return '
              'concrete notes for the final attempt: the root cause, what to '
              'change where, and what earlier attempts got wrong.',
        ),
        ('Gate failures', failuresSection(failures)),
        ('Ground rules', groundRules(worktree: ws.root, writes: false)),
      ]),
    );
    return '${o.structured!['notes']}';
  }

  // ------------------------------------------------ agents, gates, commits

  Future<AgentOutcome> runAgent(
    AgentSpec launch, {
    required String key,
    required int rung,
    required int attempt,
  }) async {
    final spec = launch;
    // Before the launch, not after: a finished agent's work is always used.
    _checkBudget(key);
    _saveInProgress(spec, key: key, rung: rung, attempt: attempt);
    var current = spec;
    var transientRetries = 0;
    var timeouts = 0;
    // Whether any launch of this call reached the API: if so, a session exists.
    var worked = spec.resume;
    while (true) {
      // Every launch, retries included, gets what is left of the phase's
      // budget at most.
      final left = budgets.phaseTokens - _spent(key);
      if (left <= 0) {
        throw _tooBig(
          key,
          spec.env['AGENT_STEP'] ?? key,
          'its runs spent the ${budgets.phaseTokens}-token phase budget',
        );
      }
      current = current.copyWith(
        resume: current.resume,
        tokenLimit: min(spec.tokenLimit ?? budgets.runTokens, left),
      );
      status.update(
        chain: tag,
        key: key,
        role: spec.role,
        model: spec.model,
        state: 'agent',
      );
      // Before the run, so a kill still leaves what it spent to be counted.
      final launchId = uuid();
      ledger.record(
        LedgerRow.launch(
          key: key,
          role: spec.role,
          rung: rung,
          attempt: attempt,
          model: spec.model,
          effort: spec.effort,
          session: current.sessionId,
          launch: launchId,
        ),
      );
      final o = await runner.run(current).orThrow();
      ledger.record(
        LedgerRow.agent(
          launch: launchId,
          key: key,
          role: spec.role,
          rung: rung,
          attempt: attempt,
          model: spec.model,
          effort: spec.effort,
          session: o.sessionId,
          subtype: o.subtype,
          status: o.status,
          turns: o.turns,
          durationMs: o.durationMs,
          usage: o.usage,
          costUsd: o.costUsd,
          calls: o.calls,
          firstContext: o.firstContext,
          peakContext: o.peakContext,
          tools: o.tools,
          denials: o.denials.take(10).toList(),
        ),
      );
      if (o.subtype == 'timeout') {
        ledger.record(
          LedgerRow.watchdog(
            key: key,
            role: spec.role,
            limit: o.watchdog ?? '',
            session: o.sessionId,
          ),
        );
      }
      await _requireProtected(key, step: spec.env['AGENT_STEP'] ?? key);
      log(
        '    ${o.subtype} · ${o.turns} turns · ${o.usage.total} tokens · '
        'context ${o.firstContext} → ${o.peakContext}'
        '${o.status == null ? '' : ' · ${o.status}'}',
      );
      if (o.subtype == 'tool_leak') {
        throw Halt(
          key,
          'the agent session loaded MCP tools despite --strict-mcp-config',
          details:
              'MCP schemas are re-sent on every turn and MCP servers run '
              'outside the sandbox (W19). Find what still loads them: '
              '`.mcp.json`, claude.ai connectors, a plugin.',
          step: spec.env['AGENT_STEP'] ?? key,
        );
      }
      final limited = o.rateLimitedUntil;
      final limitText = RegExp(
        r"hit your .*limit|usage limit",
        caseSensitive: false,
      ).hasMatch(o.text);
      // The text alone never counts: a successful agent may quote the words.
      if ((limited != null || limitText) &&
          (o.isError || o.subtype == 'crash')) {
        final until = limited ?? clock.now().add(const Duration(minutes: 15));
        var wait = until.difference(clock.now()) + const Duration(seconds: 90);
        if (wait < const Duration(minutes: 1)) {
          wait = const Duration(minutes: 1);
        }
        log(
          '  ⏸ usage limit — sleeping until ${clock.now().add(wait).toLocal()}',
        );
        ledger.record(LedgerRow.sleep(key: key, seconds: wait.inSeconds));
        await _sleep(wait, key: key);
        // The prompt cache is long gone: resuming would pay for the whole
        // conversation again. A fresh session starts from the brief.
        current = current.resume
            ? current.resumed(
                'You were paused by a usage limit. Continue exactly where you '
                'left off.',
              )
            : _freshSession(spec, 'by a usage limit');
        _saveInProgress(
          current,
          key: key,
          rung: rung,
          attempt: attempt,
          role: spec.role,
        );
        continue;
      }
      // A hung session resumed hangs again: the retry starts fresh, at once.
      if (o.subtype == 'timeout' && timeouts < _timeoutRetries) {
        timeouts++;
        log(
          '  ↻ the agent timed out (${o.watchdog ?? 'watchdog'}) — starting a '
          'fresh session',
        );
        current = _freshSession(
          spec,
          'by the watchdog (it ${o.watchdog == 'max' ? 'ran too long' : 'went quiet'})',
        );
        _saveInProgress(current, key: key, rung: rung, attempt: attempt);
        continue;
      }
      if (o.calls > 0) worked = true;
      if ((o.transient || o.subtype == 'crash') && transientRetries < 4) {
        transientRetries++;
        final wait = Duration(
          seconds: 30 * transientRetries * transientRetries,
        );
        log(
          '  ↻ ${o.apiErrorStatus ?? o.subtype} — retrying in ${wait.inSeconds}s',
        );
        await _sleep(wait, key: key);
        // A launch that never reached the API may have left no session to
        // resume: the same prompt starts again under a new id.
        current = o.calls == 0 && !worked
            ? spec.copyWith(sessionId: uuid())
            : current.resumed(
                'The previous request failed. Continue exactly where you left '
                'off.',
              );
        if (o.calls == 0 && !worked) {
          _saveInProgress(current, key: key, rung: rung, attempt: attempt);
        }
        continue;
      }
      return o;
    }
  }

  /// Whether [record]'s session was alive recently enough for its prompt cache
  /// to still hold: resuming it then is cheap, later it re-pays the whole
  /// conversation (W52). A record without a time is of unknown age.
  bool _warm(InProgress record) {
    final at = record.savedAt;
    return at != null && clock.now().difference(at) <= budgets.resumeWithin;
  }

  /// Fresh launches the watchdog gets per `runAgent` call.
  static const _timeoutRetries = 2;

  /// [spec] as a new session told that an earlier one was stopped [why] and
  /// left its work in the worktree.
  AgentSpec _freshSession(AgentSpec spec, String why) => spec.copyWith(
    sessionId: uuid(),
    prompt:
        'An earlier session at this task was stopped $why; whatever it '
        'changed is still in the worktree (`git status`, `git diff`). Pick up '
        'from there.\n\n${spec.prompt}',
  );

  void _saveInProgress(
    AgentSpec spec, {
    required String key,
    required int rung,
    required int attempt,
    String? role,
  }) {
    _key = key;
    InProgress(
      chain: tag,
      key: key,
      role: role ?? spec.role,
      rung: rung < 1 ? 1 : rung,
      attempt: attempt,
      session: spec.sessionId,
      model: spec.model,
      effort: spec.effort,
      savedAt: clock.now(),
    ).save(paths.inProgress, files: ws.files);
  }

  /// A sleep the status file explains, so nobody takes it for a hang.
  Future<void> _sleep(Duration d, {required String key}) {
    status.update(
      chain: tag,
      key: key,
      state: 'sleeping',
      until: clock.now().add(d),
    );
    return clock.sleep(d);
  }

  /// Halts when an agent or a gate left a protected path differing from
  /// HEAD: the next hook, gate or compile would run it outside any sandbox.
  /// Never reverted: a human needs to see it.
  Future<void> _requireProtected(String key, {String step = ''}) async {
    final changed = await repo.protectedChanges(selfHosting: selfHosting);
    if (changed.isEmpty) return;
    throw Halt(
      key,
      'a protected path was modified',
      details: [
        for (final c in changed.take(20)) '- `$c`',
        '',
        'No agent or gate may write these. Find out what wrote them before '
            'anything runs again; then discard the change or commit it with an '
            '"Agent-Phase: human" trailer.',
      ].join('\n'),
      step: step,
    );
  }

  void _checkBudget(String key) {
    final budget = tokenBudget(historyPath, files: ws.files);
    if (budget == null) return;
    final used = ledger.usage.total;
    if (used > budget) {
      throw Halt(
        key,
        'token budget exceeded: $used > $budget '
        '($budgetFactor × the median of earlier chains)',
      );
    }
  }

  /// Headroom over a typical chain: some chains genuinely need far more.
  static const budgetFactor = 10;

  /// [budgetFactor] × the median of finished chains' totals; none until two
  /// exist.
  static int? tokenBudget(
    String historyPath, {
    FileStore files = const IoFileStore(),
  }) {
    if (!files.exists(historyPath)) return null;
    final totals = <int>[];
    final lines = const LineSplitter().convert(
      files.read(historyPath).orThrow(),
    );
    for (final l in lines) {
      if (l.trim().isEmpty) continue;
      try {
        totals.add(
          ((jsonDecode(l) as Map<String, Object?>)['tokens']! as num).toInt(),
        );
      } on FormatException {
        // A half-written line is no chain's total.
      } on TypeError {
        // Nor is one of the wrong shape.
      }
    }
    totals.sort();
    if (totals.length < 2) return null;
    final mid = totals.length ~/ 2;
    final median = totals.length.isOdd
        ? totals[mid]
        : (totals[mid - 1] + totals[mid]) ~/ 2;
    return median * budgetFactor;
  }

  /// Runs gate [args], recording [key], the unit of work, in the ledger.
  Future<GateOutcome> runGate(List<String> args, {String key = ''}) async {
    // Checked before every gate, stale or not: a pubspec the orchestrator
    // commits after this gate must hold no source agents may not add.
    final problems = await pubspecProblems(ws, selfHosting: selfHosting);
    if (problems.isNotEmpty) {
      throw _dependencyHalt(key.isEmpty ? 'gate ${args.first}' : key, problems);
    }
    final overridden = _spendOverride(args, key);
    if (overridden != null) return overridden;
    if (dependenciesStale(ws)) {
      log('    (a pubspec changed: resolving dependencies before the gate)');
      await _resolve(key.isEmpty ? 'gate ${args.first}' : key);
    }
    var g = await _gateOnce(args, key);
    if (!g.ok && offlineFailure(g)) {
      log(
        '    gate ${args.first} hit an infrastructure failure (pub.dev '
        'unreachable); resolving dependencies and running it again',
      );
      await _resolve(key.isEmpty ? 'gate ${args.first}' : key);
      await _sleep(const Duration(seconds: 30), key: key);
      g = await _gateOnce(args, key);
      if (!g.ok && offlineFailure(g)) {
        throw Halt(
          'gate ${args.first}',
          'the gate reached for pub.dev twice; no agent can fix that',
          details: fenced(g.feedback, 'json'),
        );
      }
    }
    return g;
  }

  /// The passing verdict that replaces gate [args] of unit [key] when a human
  /// overrode it, once; null for every other gate run.
  GateOutcome? _spendOverride(List<String> args, String key) {
    final o = _override;
    if (o == null || o.key != key) return null;
    _override = null;
    _overrideReason = o.reason;
    ledger.record(LedgerRow.override(key: key, reason: o.reason));
    log('    gate ${args.first}: overridden by a human — ${o.reason}');
    _key = key;
    return GateOutcome(0, {
      'gate': args.first,
      'ok': true,
      'summary': 'overridden: ${o.reason}',
    }, '');
  }

  /// A gate that failed resolving packages rather than on the code: the
  /// sandbox is offline, so pub reaching for pub.dev means stale resolution.
  static bool offlineFailure(GateOutcome g) =>
      _offline.hasMatch(g.raw) || _offline.hasMatch(jsonEncode(g.json));

  static final _offline = RegExp(
    r"Failed host lookup: '?pub\.dev|pub\.dev/api/|"
    r'Got socket error trying to find package',
  );

  Future<GateOutcome> _gateOnce(List<String> args, String key) async {
    final started = clock.now();
    final where = key.isEmpty ? 'gate ${args.first}' : key;
    var g = await _launchGate(args, key, where);
    if (g.timedOut || g.exitCode < 0 || g.exitCode == 137) {
      log(
        g.timedOut
            ? '    gate ${args.first} timed out; running it again'
            : '    gate ${args.first} was killed (exit ${g.exitCode}); running it again',
      );
      g = await _launchGate(args, key, where);
      if (g.timedOut) {
        throw Halt(
          'gate ${args.first}',
          'the gate timed out twice',
          details:
              'Past ${budgets.gateTimeout(args.first).inMinutes} minutes both '
              'times (`budgets:` in `tool/agentctl/config.yaml`). A hang is a '
              'defect of the code under test or of the machine, not something '
              'another agent attempt fixes.\n\n'
              '${fenced(tail(g.raw, 30), 'text')}',
          step: key.contains('/') ? key.split('/').first : '',
        );
      }
    }
    final packagesRun = g.json['packages_run'];
    final cached = g.json['cached'];
    ledger.record(
      LedgerRow.gate(
        gate: args.join(' '),
        key: key,
        ok: g.ok,
        exit: g.exitCode,
        summary: g.summary,
        seconds: clock.now().difference(started).inSeconds,
        packagesRun: packagesRun is int ? packagesRun : null,
        packagesCached: cached is List ? cached.length : null,
      ),
    );
    log('    gate ${args.first}: ${g.ok ? '✔' : '✘'} ${g.summary}');
    if (!g.ok) g.evidence = _evidence(g);
    return g;
  }

  /// `--no-cache` for the first chain gate of this chain: the end of a chain
  /// is every test, run in full (W71). Once a chain-gate run is on the
  /// ledger, re-runs may skip the packages that passed on the same inputs.
  List<String> _cacheFlag(List<String> args) {
    if (args.first != 'chain-gate') return const [];
    final ran = ledger.rows().any(
      (r) => r is GateRow && r.gate.startsWith('chain-gate '),
    );
    return ran ? const [] : const ['--no-cache'];
  }

  /// One run of gate [args]: marks the status, runs it under the watchdog,
  /// checks nothing protected changed, and records a kill.
  Future<GateOutcome> _launchGate(
    List<String> args,
    String key,
    String where,
  ) async {
    _key = key;
    status.update(
      chain: tag,
      key: where,
      role: 'gate',
      model: '',
      state: 'gate',
    );
    final started = clock.now();
    final g = await gates.run([...args, ..._cacheFlag(args)]);
    if (g.timedOut) {
      ledger.record(
        LedgerRow.gateWatchdog(
          key: key,
          gate: args.join(' '),
          seconds: clock.now().difference(started).inSeconds,
        ),
      );
    }
    await _requireProtected(where);
    return g;
  }

  /// The failing output in [g]'s report, cut down for the next brief.
  String _evidence(GateOutcome g) {
    final report = g.report;
    if (report == null || !ws.exists(report)) return '';
    try {
      final details = (jsonDecode(ws.read(report)) as Map)['details'];
      return details is Map
          ? reportEvidence(details.cast<String, Object?>())
          : '';
    } on FormatException {
      return '';
    }
  }

  void _markGatePhase(String key) => InProgress(
    chain: tag,
    key: key,
    role: 'gate',
    rung: 1,
    attempt: 0,
    session: '',
    model: '',
    effort: '',
  ).save(paths.inProgress, files: ws.files);

  Future<String> commitPhase({
    required String subject,
    required Map<String, String> trailers,
    required CommitScope scope,
    String body = '',
  }) async {
    await _agentctlCodegen();
    // Only snap renders goldens; a PNG changed any other way (a forced update
    // in test code, a hand edit) would slip past the human's review.
    if (trailers['Phase'] != 'snap') {
      final images = [
        for (final c in await repo.pending())
          if (isGoldenImage(c.path)) c.toString(),
      ];
      if (images.isNotEmpty) {
        throw Halt(
          trailers['Step'] ?? trailers['Phase'] ?? 'commit',
          'golden images changed outside the snap phase: '
          '${images.take(10).join(', ')}',
          step: trailers['Step'] ?? '',
        );
      }
    }
    final reason = _overrideReason;
    final sha = await repo.commit(
      subject: subject,
      body: body,
      trailers: {...trailers, 'Override': ?reason},
      scope: scope,
    );
    _overrideReason = null;
    InProgress.clear(paths.inProgress, files: ws.files);
    await refreshCommits();
    await repo.push(branch);
    return sha;
  }

  /// Regenerates agentctl's own generated files before the phase commit; a
  /// failure is logged and the next gate judges the tree (D11).
  Future<void> _agentctlCodegen() async {
    final pending = [for (final c in await repo.pending()) c.path];
    if (!wantsCodegen(ws, pending, selfHosting: selfHosting)) return;
    final r = await agentctlCodegen(
      ws,
      launcher,
      commonEnv(
        topic: topic,
        chain: chainNumber,
        worktree: ws.root,
        sdk: sdk,
        paths: paths,
        selfHosting: selfHosting,
      ),
    );
    if (!r.ok) {
      log('agentctl codegen failed (exit ${r.exitCode}): ${r.output.trim()}');
    }
  }

  /// The saved review of [stage], or null: a damaged file is set aside and
  /// that review runs again.
  ReviewState? _reviewState(String stage) => readJson(
    paths.review(tag, stage),
    ReviewState.fromJson,
    log: log,
    files: ws.files,
  );

  /// Every chain's disputes, as one file keeps them.
  Map<String, Object?> _allDisputes() =>
      readJson(paths.disputes, (j) => j, log: log, files: ws.files) ?? {};

  Map<String, Object?> _disputes() =>
      ((_allDisputes()[tag] as Map?) ?? {}).cast<String, Object?>();

  void _saveDisputes(Map<String, Object?> chainDisputes) {
    final all = _allDisputes();
    all[tag] = chainDisputes;
    writeAtomic(paths.disputes, jsonEncode(all), files: ws.files);
  }

  // ---------------------------------------------------------------- PR body

  Future<String> renderBody(String status, {String narrative = ''}) async =>
      renderChainPr(
        templates: repo.templates,
        topic: topic,
        chain: chain,
        status: status,
        commits: commits,
        ledger: ledger,
        disputes: _disputes(),
        reviews: {
          for (final stage in ['spec', 'quality']) stage: ?_reviewState(stage),
        },
        chainIssue: chainIssue?.number,
        featureIssue: featureIssue,
        featureBranch: featBranch,
        narrative: narrative,
        stack: stackLine,
        lessons: lessonsAdded,
        goldens: await goldenLinks(),
        bench: readJson(paths.bench(tag), (j) => j, log: log, files: ws.files),
        started: _started,
        now: clock.now(),
      );

  /// Everything GitHub only shows, recomputed from current state: the PR
  /// body and labels, the chain issue's checklist and card. Each part has its
  /// own try and the short budget; one that fails is logged, never fatal, and
  /// the next run starts with a sync again. [status] is `running`,
  /// `halted at …` or `ready for review`.
  Future<void> syncGitHub(String status, {String narrative = ''}) async {
    final pr = this.pr;
    if (pr == null) return;
    this.status.update(chain: tag, state: 'github');
    final halted = status.startsWith('halted');
    final ready = status == 'ready for review';
    final overridden =
        commits.any((c) => c.trailers.containsKey('Override')) ||
        ledger.rows().any((r) => r is OverrideRow);
    final deferred = [
      for (final stage in ['spec', 'quality']) ?_reviewState(stage),
    ].any((r) => r.deferred.isNotEmpty);
    final shown = await _display(
      'the PR',
      () async => github
          .editPr(
            pr.number,
            body: await renderBody(status, narrative: narrative),
            addLabels: [
              if (halted)
                'agent:halted'
              else if (ready)
                'agent:ready'
              else
                'agent:running',
              if (overridden) 'agent:overridden',
              if (deferred) 'agent:deferred',
            ],
            removeLabels: [
              if (!halted) 'agent:halted',
              if (!ready) 'agent:ready',
              if (halted || ready) 'agent:running',
            ],
          )
          .orThrow(),
    );
    final issue = chainIssue;
    final tracked = issue == null
        ? true
        : await _display('the chain issue', () async {
            await syncChecklist(github, issue.number, {
              for (final c in commits)
                if (c.chain == tag && c.phase == 'done') c.step!,
            });
            if (!halted) {
              await setCard(
                board,
                issue.number,
                ready ? BoardStatus.inReview : BoardStatus.inProgress,
              );
            }
          });
    if (shown && tracked) {
      if (ws.files.exists(paths.needsSync)) ws.files.delete(paths.needsSync);
    }
  }

  /// Runs a GitHub write that is only for show, with the short budget. A
  /// failure is logged and flagged for the next [syncGitHub]; true when the
  /// write went through.
  Future<bool> _display(String what, Future<void> Function() write) async {
    try {
      await InfraRetry.display(write);
      return true;
    } on GateError catch (e) {
      log('  (could not update $what: ${e.message})');
    } on FormatException catch (e) {
      log('  (could not update $what: ${e.message})');
    }
    writeAtomic(paths.needsSync, '', files: ws.files);
    return false;
  }
}

/// A re-run found its halt unchanged and stopped before doing anything.
class _HaltRepeated implements Exception {
  const _HaltRepeated();
}

String _lower(String s) => s.isEmpty ? s : s[0].toLowerCase() + s.substring(1);

String _type(Step s) {
  final m = RegExp(r'^(\w+)').firstMatch(s.commit);
  return m?[1] ?? 'feat';
}

/// `[topic] Chain NN: name` — the prefix alone finds it.
String chainIssueTitle(String topic, String tag, String name) =>
    '[$topic] Chain $tag${name.isEmpty ? '' : ': $name'}';

String titleOfChain(Chain c) {
  final words = c.name.substring(3).split(RegExp(r'[-_]+'));
  final text = words.join(' ');
  return text.isEmpty ? c.name : text[0].toUpperCase() + text.substring(1);
}

/// The feature issue number from requirements.md's `**GitHub issue**` cell.
int? featureIssueNumber(String requirements) {
  final m = RegExp(
    r'^\|\s*\*\*GitHub issue\*\*\s*\|[^#\n]*#(\d+)',
    multiLine: true,
  ).firstMatch(requirements);
  return m == null ? null : int.parse(m[1]!);
}
