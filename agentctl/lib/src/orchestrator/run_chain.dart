/// `agentctl run-chain <topic> <NN>`: one autonomous chain run. Code decides
/// every transition; agents only write code, tests and findings. Git trailers
/// record each phase boundary, so re-running the same command resumes.
library;

import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:yaml/yaml.dart';

import '../commands/plan_check.dart';
import '../commands/snap.dart' show isGoldenImage;
import '../commands/spec_docs.dart'
    show setFrontmatterStatus, setFrontmatterValue;
import '../estimates.dart';
import '../result.dart';
import '../shell.dart';
import '../spec.dart';
import '../workspace.dart';
import '../config.dart' show BoardStatus;
import 'board.dart';
import 'briefs.dart';
import 'claude.dart';
import 'gate_runner.dart';
import 'github.dart';
import 'ledger.dart';
import 'native_assets.dart';
import 'paths.dart';
import 'pr_body.dart';
import 'repo.dart';
import 'roles.dart';
import 'run_notes.dart';
import 'stack.dart';
import 'trailers.dart';

typedef Log = void Function(String line);

/// A review finding that survived (or didn't) its skeptic.
class Finding {
  Finding(
    this.id,
    this.data, {
    this.refuted = false,
    this.skeptic = '',
    this.challenged = false,
  });

  factory Finding.fromJson(Map<String, Object?> j) => Finding(
    '${j['id']}',
    (j['data']! as Map).cast<String, Object?>(),
    refuted: j['refuted'] == true,
    skeptic: '${j['skeptic'] ?? ''}',
    challenged: j['challenged'] != false,
  );

  final String id;
  final Map<String, Object?> data;
  bool refuted;
  String skeptic;

  /// Whether its skeptic has run; the state is saved after every agent, so a
  /// halt mid-review loses nothing already paid for.
  bool challenged;

  String get title => '${data['title']}';
  String get file => '${data['file']}';
  int get line => (data['line'] as num?)?.toInt() ?? 1;
  String get category => '${data['category']}';
  String get package => '${data['package'] ?? ''}';
  bool get isCorrectness => category == 'correctness' || category == 'spec';

  /// A defect in a test (a vacuous property, a weak generator): no new test
  /// can fail on it, so it can't be pinned.
  bool get inTest => file.contains('/test/') || file.startsWith('test/');

  Map<String, Object?> toJson() => {
    'id': id,
    'data': data,
    'refuted': refuted,
    'skeptic': skeptic,
    'challenged': challenged,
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

  void addFindings(String prefix, AgentOutcome o) {
    for (final f
        in ((o.structured?['findings'] as List?) ?? const [])
            .cast<Map<String, Object?>>()) {
      findings.add(Finding('$prefix${findings.length + 1}', f));
    }
  }

  Iterable<Finding> get confirmed => findings.where((f) => !f.refuted);

  Map<String, Object?> toJson() => {
    'posted': posted,
    'complete': complete,
    'reviewed': reviewed,
    'findings': [for (final f in findings) f.toJson()],
  };
}

class LadderResult {
  LadderResult(this.rung, {this.dispute});

  /// The rung that passed (0: the gate passed before any agent ran).
  final int rung;

  /// Set when an arbitrated role disputed a test instead of finishing.
  final AgentOutcome? dispute;

  bool get passed => dispute == null;
}

class ChainRun {
  ChainRun({
    required this.ws,
    required this.topic,
    required this.chainNumber,
    required this.paths,
    required this.github,
    this.board,
    required this.runner,
    required this.gates,
    required this.sdk,
    required this.log,
    Future<void> Function(Duration)? sleep,
    DateTime Function()? now,
    Future<void> Function()? resolveDependencies,
    String? historyPath,
  }) : repo = Repo(ws),
       sleep = sleep ?? Future<void>.delayed,
       now = now ?? DateTime.now,
       historyPath = historyPath ?? StatePaths.history() {
    this.resolveDependencies = resolveDependencies ?? _pubGet;
  }

  final Workspace ws;
  final String topic;
  final int chainNumber;
  final StatePaths paths;
  final GitHub github;

  /// Null without a config: no board writes.
  final Board? board;
  final AgentRunner runner;
  final Gates gates;
  final String sdk;
  final Log log;
  final Repo repo;
  final Future<void> Function(Duration) sleep;
  final DateTime Function() now;

  /// `flutter pub get` outside the sandbox, so sandboxed gates resolve offline.
  late final Future<void> Function() resolveDependencies;

  /// Finished chains' token totals, for the budget.
  final String historyPath;

  late final Plan plan;
  late final Chain chain;
  late final Ledger ledger = Ledger(paths.ledger(tag));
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
  int? featureIssue;
  final _started = DateTime.now();
  String lessonsAdded = '';

  // ---------------------------------------------------------------- state

  bool has(
    String phase, {
    String? step,
    String? goal,
    String? review,
    String? finding,
  }) => commits.any(
    (c) =>
        c.chain == tag &&
        c.phase == phase &&
        (step == null || c.step == step) &&
        (goal == null || c.goal == goal) &&
        (review == null || c.review == review) &&
        (finding == null || c.finding == finding),
  );

  TrailerCommit? lastFor(String step) =>
      commits.where((c) => c.step == step).lastOrNull;

  Future<void> refreshCommits() async {
    final base = await repo.git.out(['merge-base', 'HEAD', baseRef]);
    commits = await repo.commitsSince(base);
  }

  Future<String> chainBase() => repo.git.out(['merge-base', 'HEAD', baseRef]);

  /// The first unit of work not yet recorded by a commit.
  String nextUnit() {
    for (final (goal, steps) in chain.goals) {
      for (final s in steps) {
        if (has('done', step: s.id)) continue;
        if (s.tdd != 'none' && !has('red', step: s.id)) return '${s.id}/red';
        if (s.tdd != 'characterize' && !has('green', step: s.id)) {
          return '${s.id}/green';
        }
        if (s.goldens.isNotEmpty && !has('snap', step: s.id)) {
          return '${s.id}/snap';
        }
        if (!has('polish', step: s.id)) return '${s.id}/polish';
        return '${s.id}/check';
      }
      if (!has('goal', goal: goal)) return 'goal/$goal';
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
    String goal = '',
    String review = '',
    String finding = '',
    int rung = 0,
  }) => {
    'Topic': topic,
    'Chain': tag,
    'Step': step,
    'Goal': goal,
    'Phase': phase,
    'Review': review,
    'Finding': finding,
    if (rung > 0) 'Rung': '$rung',
  };

  // -------------------------------------------------------------- the run

  /// Exit code asking the caller to start agentctl again: preflight's switch
  /// or restack changed the agentctl code this process already runs.
  static const restartCode = 75;

  Future<int> run() async {
    if (!await preflight()) return restartCode;
    try {
      for (final (goal, steps) in chain.goals) {
        for (final s in steps) {
          await runStep(s, goal);
        }
        await runGoal(goal);
      }
      await runChainGate();
      await runBench();
      await runReview('spec');
      await runReview('quality');
      await wrapUp();
      return 0;
    } on Halt catch (h) {
      await reportHalt(h);
      return 1;
    }
  }

  // ------------------------------------------------------------ preflight

  /// Whether [branch] already carries step commits of this chain.
  Future<bool> _hasStepCommits() async {
    for (final ref in [branch, 'origin/$branch']) {
      final exists = await ws.run('git', [
        'rev-parse',
        '--verify',
        '--quiet',
        ref,
      ]);
      if (!exists.ok) continue;
      final commits = parseLog(
        await repo.git.out([
          'log',
          '--format=%H%x1f%s%x1f%B%x1e',
          'origin/$featBranch..$ref',
        ]),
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
    final issues = planIssues(ws, plan);
    if (issues.isNotEmpty) {
      throw GateError(
        'plan-check failed:\n${issues.take(20).map((i) => '  $i').join('\n')}',
      );
    }
    chain = plan.chain(chainNumber);
    if (chain.isHuman) {
      throw GateError('chain $tag is run by hand — follow its step files');
    }
    await board?.ensureReady();
    paths.ensure();

    final current = await repo.git.branch();
    final record = InProgress.load(paths.inProgress);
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
    if (dirty.isNotEmpty && (record == null || record.chain != tag)) {
      throw GateError(
        'uncommitted changes and no interrupted phase to resume:\n'
        '${dirty.take(15).map((c) => '  $c').join('\n')}\n'
        'Commit them with an "Agent-Phase: human" trailer (see the halt '
        'report template) or discard them.',
      );
    }

    log('▶ preflight  $topic chain $tag (${chain.name})');
    final agentctl = await _agentctlCode();
    await repo.fetch();
    featureIssue = featureIssueNumber(ws.read(plan.requirements));

    // A chain that has started gets no merges mid-run: they would land
    // lower-chain lines in a step's diff. They wait for the next restack.
    final started =
        (record != null && record.chain == tag) ||
        dirty.isNotEmpty ||
        await _hasStepCommits();
    for (final line in await restack(
      ws,
      topic,
      plan,
      github,
      running: started ? branch : null,
    )) {
      log('  $line');
    }

    if (chainNumber > 1) {
      final prevTag = (chainNumber - 1).toString().padLeft(2, '0');
      final prev = await github.findPr(head: chainBranch(topic, prevTag));
      final stack = stackBase(topic, tag, prev);
      baseRef = stack.baseRef;
      prBase = stack.prBase;
    }

    if (current != branch) {
      if (await repo.git.branchExists(branch)) {
        await repo.git.out(['switch', branch]);
      } else if (await repo.remoteBranchExists(branch)) {
        await repo.git.out(['switch', '--track', 'origin/$branch']);
      } else {
        await repo.git.out(['switch', '-c', branch, baseRef]);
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
        body:
            '${titleOfChain(chain)}: ${chain.steps.length} steps in '
            '${chain.goals.length} goal(s).',
        trailers: trailersFor('start'),
        scope: CommitScope(allowed: (_) => false),
      );
      await refreshCommits();
    }
    await repo.push(branch);
    if (await _agentctlCode() != agentctl) {
      log('  agentctl changed on $baseRef; restarting it');
      return false;
    }

    await resolveDependencies();
    chainIssue = await github.findIssue(chainIssueTitle(topic, tag, ''));
    pr =
        await github.findPr(head: branch) ??
        await github.createPr(
          head: branch,
          base: prBase,
          title: '$topic · chain $tag: ${titleOfChain(chain)}',
          body: await renderBody('running'),
        );
    await github.editPr(
      pr!.number,
      addLabels: ['agent:running'],
      removeLabels: ['agent:halted', 'agent:ready'],
    );
    final feature = featureIssue;
    if (feature != null) {
      final milestone = (await github.issue(feature)).milestoneNumber;
      if (milestone != null) await github.setMilestone(pr!.number, milestone);
      await board?.setStatus(feature, BoardStatus.inProgress);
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

  /// The committed agentctl code, as git tree entries.
  Future<String> _agentctlCode() => repo.git.out([
    'ls-tree',
    'HEAD',
    'tool/agentctl/lib',
    'tool/agentctl/bin',
    'tool/agentctl/pubspec.yaml',
  ]);

  Future<void> _pubGet() async {
    final r = await ws.shell.runWithEnv(
      'flutter',
      ['pub', 'get'],
      cwd: ws.root,
      env: {'PATH': '$sdk/bin:${Platform.environment['PATH']}'},
    );
    if (!r.ok) {
      throw GateError('flutter pub get failed:\n${tail(r.output, 20)}');
    }
    markResolved(ws);
    await seedNativeAssets(ws);
  }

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

  static bool inAnyPackage(String path) =>
      path == 'pubspec.lock' ||
      path.startsWith('packages/') ||
      path.startsWith('apps/');

  String scopeOf(Step s) {
    final m = RegExp(r'^\w+\(([^)]+)\)').firstMatch(s.commit);
    return m == null ? '' : '(${m[1]})';
  }

  Future<void> runStep(Step s, String goal) async {
    if (has('done', step: s.id)) return;
    log('▶ ${s.id}  ${s.title}');
    var human = lastFor(s.id)?.phase == 'human';
    if (s.tdd != 'none' && !has('red', step: s.id)) {
      await phaseRed(s, goal, gateFirst: human);
      human = false;
    }
    if (s.tdd != 'characterize' && !has('green', step: s.id)) {
      await phaseGreen(s, goal, gateFirst: human);
      human = false;
    }
    if (s.goldens.isNotEmpty && !has('snap', step: s.id)) {
      await phaseSnap(s, goal);
      human = false;
    }
    if (!has('polish', step: s.id)) {
      await phasePolish(s, goal, gateFirst: human);
    }
    await phaseCheck(s, goal);
  }

  Future<void> phaseRed(Step s, String goal, {bool gateFirst = false}) async {
    final characterize = s.tdd == 'characterize';
    final r = await climb(
      key: '${s.id}/red',
      role: role('test-writer'),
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
              '**$topic**, chain $tag, goal $goal. Rung $rung of 5.',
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
        ('', stepContext(ws, plan, s, role('test-writer'))),
        ('Previous attempts', failuresSection(failures, rung)),
        ('Diagnosis of earlier failures', notes ?? ''),
      ]),
    );
    await commitPhase(
      subject: 'test${scopeOf(s)}: ${s.id} pin ${_lower(s.title)}',
      trailers: trailersFor('red', step: s.id, goal: goal, rung: r.rung),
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

  Future<void> phaseGreen(Step s, String goal, {bool gateFirst = false}) async {
    String? ruling;
    var startRung = 1;
    var first = gateFirst;
    while (true) {
      final r = await climb(
        key: '${s.id}/green',
        role: role('implementer'),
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
                '**$topic**, chain $tag, goal $goal. Rung $rung of 5.',
          ),
          (
            'Your task',
            s.tdd == 'none'
                ? 'Carry out every bullet of **Do**. This step has no red phase; '
                      'you may delete test files that only covered deleted code, '
                      'never edit one.'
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
          ('', stepContext(ws, plan, s, role('implementer'))),
          ('Previous attempts', failuresSection(failures, rung)),
          ('Diagnosis of earlier failures', notes ?? ''),
        ]),
      );
      if (r.passed) {
        await commitPhase(
          subject: '${_type(s)}${scopeOf(s)}: ${s.id} green',
          trailers: trailersFor('green', step: s.id, goal: goal, rung: r.rung),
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
      if (count > 1) {
        throw Halt(
          '${s.id} green',
          'a second test dispute in one step',
          details: fenced(
            const JsonEncoder.withIndent('  ').convert(dispute),
            'json',
          ),
          step: s.id,
        );
      }
      final verdict = await arbitrate(s, dispute);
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
          await redFix(s, goal, text);
          ruling = '$text\n\nThe test has been corrected accordingly.';
        default:
          ruling = text;
      }
      startRung = _rungOf(r);
      first = false;
    }
  }

  int _rungOf(LadderResult r) => r.rung < 1 ? 1 : r.rung;

  Future<void> redFix(Step s, String goal, String ruling) async {
    final r = await climb(
      key: '${s.id}/green/red-fix',
      role: role('test-writer'),
      gate: ['red', topic, s.id, '--fix'],
      phase: 'red-fix',
      step: s.id,
      packages: dirsOf(s).join(' '),
      brief: (rung, failures, notes) => sections([
        (
          '',
          'You are the **test-writer** for step ${s.id} of **$topic**. The '
              'arbiter ruled one of your pinned tests wrong. Rung $rung of 5.',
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
        ('', stepContext(ws, plan, s, role('test-writer'))),
        ('Previous attempts', failuresSection(failures, rung)),
      ]),
    );
    await commitPhase(
      subject: 'test${scopeOf(s)}: ${s.id} correct a pinned test',
      trailers: trailersFor('red-fix', step: s.id, goal: goal, rung: r.rung),
      scope: CommitScope(allowed: inStep(s), include: (c) => c.isTest),
    );
  }

  Future<void> phasePolish(
    Step s,
    String goal, {
    bool gateFirst = false,
  }) async {
    final key = '${s.id}/polish';
    final record = InProgress.load(paths.inProgress);
    // Re-snapshot the tests only if the lint-fixer hasn't started editing.
    if (record == null || record.key != key || record.role == 'gate') {
      _markGatePhase(key);
      await runGate(['polish', topic, s.id]);
    }
    final verify = ['polish', topic, s.id, '--verify'];
    final v = await runGate(verify);
    var rung = 0;
    if (!v.ok) {
      final r = await climb(
        key: key,
        role: role('lint-fixer'),
        gate: verify,
        phase: 'polish',
        step: s.id,
        prior: [v],
        packages: dirsOf(s).join(' '),
        brief: (rung, failures, notes) => sections([
          (
            '',
            'You are the **lint-fixer** for step ${s.id} of **$topic**. '
                'Rung $rung of 5.',
          ),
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
          ('What the gate reports', failuresSection(failures, 3)),
          ('', stepContext(ws, plan, s, role('lint-fixer'))),
          ('Diagnosis of earlier failures', notes ?? ''),
        ]),
      );
      rung = r.rung;
    }
    await commitPhase(
      subject: 'style${scopeOf(s)}: ${s.id} polish',
      trailers: trailersFor('polish', step: s.id, goal: goal, rung: rung),
      scope: CommitScope(allowed: inStep(s)),
    );
  }

  /// Renders the step's declared goldens. No agent: whether the pixels are
  /// right is for the human merging the chain PR, and an unstable or
  /// undeclared golden needs a human's call, so a failure halts.
  Future<void> phaseSnap(Step s, String goal) async {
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
      trailers: trailersFor('snap', step: s.id, goal: goal),
      scope: CommitScope(allowed: inStep(s)),
    );
  }

  /// Check findings only a human may resolve: a fix would commit outside the
  /// step's packages or touch a golden image outside snap.
  static const _humanOnlyCheck = ['outside_packages', 'undeclared_images'];

  Future<void> phaseCheck(Step s, String goal) async {
    final key = '${s.id}/check';
    final gate = ['check', topic, s.id];
    final record = InProgress.load(paths.inProgress);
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
      final r = await climb(
        key: key,
        role: role('fixer'),
        gate: gate,
        phase: 'fix',
        step: s.id,
        prior: [?g],
        packages: dirsOf(s).join(' '),
        brief: (rung, failures, notes) => sections([
          (
            '',
            'You are the **fixer** for the check of step ${s.id} of '
                '**$topic**. Rung $rung of 5.',
          ),
          (
            'Your task',
            [
              "The step's check gate is red. Fix exactly what it reports, "
                  "inside the step's packages:",
              '- `forbidden`: rewrite the added lines so no `forbid:` pattern '
                  'matches, keeping the behaviour. Each pattern is a **Don\'t** '
                  'of the step.',
              if (red != null)
                '- `missing_cases` / `test_drift`: the tests changed after the '
                    'red commit `${red.sha}`. Restore those test files from it '
                    '(`git show ${red.sha}:<path>`) and make the code pass '
                    'them. Never change a test to fit the code.'
              else
                '- `missing_cases`: add each listed case, named exactly as '
                    'planned, as one plain string literal.',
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
          ('', stepContext(ws, plan, s, role('fixer'))),
          ('What the gate reports', failuresSection(failures, rung)),
          ('Diagnosis of earlier failures', notes ?? ''),
        ]),
      );
      await commitPhase(
        subject: 'fix${scopeOf(s)}: ${s.id} check',
        trailers: trailersFor(
          'check-fix',
          step: s.id,
          goal: goal,
          rung: r.rung,
        ),
        scope: CommitScope(allowed: inStep(s)),
      );
    }
    await commitPhase(
      subject: s.commit,
      body: 'Step ${s.id}: ${s.title}',
      trailers: trailersFor('done', step: s.id, goal: goal),
      scope: CommitScope(allowed: inStep(s)),
    );
    await updateBody('running');
  }

  // ------------------------------------------------------ goal and chain

  Future<void> runGoal(String goal) async {
    if (has('goal', goal: goal)) return;
    final first = commits.firstWhere((c) => c.chain == tag && c.goal == goal);
    final base = await repo.git.out(['rev-parse', '${first.sha}^']);
    log(
      '▶ goal $goal  workspace gate (just test, lint, format, diff coverage)',
    );
    final gate = ['goal', topic, tag, goal, '--base=$base'];
    final rung = await _greenOrFix(
      'goal/$goal',
      gate,
      'goal $goal of chain $tag',
    );
    await commitPhase(
      subject: 'chore($topic): chain $tag goal $goal green',
      trailers: trailersFor('goal', goal: goal, rung: rung),
      scope: const CommitScope(allowed: inAnyPackage),
    );
    await updateBody('running');
  }

  Future<void> runChainGate() async {
    if (has('chain-gate')) return;
    log('▶ chain gate  whole chain diff');
    final gate = ['chain-gate', topic, tag, '--base=${await chainBase()}'];
    final rung = await _greenOrFix('chain-gate', gate, 'chain $tag');
    await commitPhase(
      subject: 'chore($topic): chain $tag green',
      trailers: trailersFor('chain-gate', rung: rung),
      scope: const CommitScope(allowed: inAnyPackage),
    );
  }

  /// Report-only benchmark medians for the PR body. Kept in the state dir, not
  /// committed: a timing is a fact about this machine, not about the code.
  Future<void> runBench() async {
    final file = File(paths.bench(tag));
    if (file.existsSync()) return;
    log('▶ bench  report-only timings');
    final g = await runGate(['bench', topic]);
    if (g.broken) return;
    file
      ..parent.createSync(recursive: true)
      ..writeAsStringSync(jsonEncode(g.json));
  }

  /// PNGs the chain's snap commits wrote, as links for the PR body.
  Future<List<String>> goldenLinks() async => [
    for (final c in commits.where((c) => c.phase == 'snap'))
      for (final path in (await repo.git.out([
        'diff-tree',
        '--no-commit-id',
        '--name-only',
        '-r',
        c.sha,
      ])).split('\n'))
        if (path.endsWith('.png')) '[$path](${await blobUrl(path)})',
  ];

  /// Runs [gate]; while it's red, the fixer climbs the ladder. Returns the
  /// rung that got it green (0 when it already was).
  Future<int> _greenOrFix(String key, List<String> gate, String what) async {
    final record = InProgress.load(paths.inProgress);
    GateOutcome? g;
    if (record == null || record.key != key || record.role == 'gate') {
      _markGatePhase(key);
      g = await runGate(gate, key: key);
      if (g.ok) return 0;
    }
    final head = await repo.git.head();
    final r = await climb(
      key: key,
      role: role('fixer'),
      gate: gate,
      phase: 'fix',
      step: key,
      prior: [?g],
      brief: (rung, failures, notes) => sections([
        ('', 'You are the **fixer** for $what of **$topic**. Rung $rung of 5.'),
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
        ('What the gate reports', failuresSection(failures, 3)),
        ('Chain', 'Steps: `${chain.dir}/`. Plan: `${plan.dir}/plan.md`.'),
        ('Lessons from earlier chains', lessonsFor(ws, role('fixer'))),
        ('Diagnosis of earlier failures', notes ?? ''),
      ]),
    );
    return r.rung;
  }

  // --------------------------------------------------------------- review

  Future<void> runReview(String stage) async {
    if (has('review', review: stage)) return;
    log('▶ review  $stage');
    final file = File(paths.review(tag, stage));
    void save(ReviewState state) =>
        file.writeAsStringSync(jsonEncode(state.toJson()));
    final state = file.existsSync()
        ? ReviewState.fromJson(
            jsonDecode(file.readAsStringSync()) as Map<String, Object?>,
          )
        : ReviewState([]);
    if (!state.complete) await conductReview(stage, state, save);
    await challengeFindings(stage, state, save);
    if (!state.posted) {
      await postReview(stage, state);
      state.posted = true;
      save(state);
    }
    for (final f in state.confirmed) {
      if (has('review-fix', review: stage, finding: f.id)) continue;
      await fixFinding(stage, f);
    }
    var rung = 0;
    if (state.confirmed.isNotEmpty) {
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
          '${state.findings.length - state.confirmed.length} refuted.',
      trailers: trailersFor('review', review: stage, rung: rung),
      scope: const CommitScope(allowed: inAnyPackage),
    );
    await updateBody('running');
  }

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
          state.addFindings('S', await _reviewStep(s, steps, own));
        }
        state.reviewed.add(s.id);
        save(state);
      }
    } else {
      final reviewer = role('quality-reviewer');
      final base = await chainBase();
      final o = await runFixed(
        key: 'review/$stage',
        role: reviewer,
        brief: sections([
          (
            '',
            'You are the **${reviewer.name}** for chain $tag of **$topic**.',
          ),
          (
            'What to review',
            'The chain diff, below. Steps: `${chain.dir}/`. Plan: '
                '`${plan.dir}/plan.md`. Requirements: `${plan.requirements}`.',
          ),
          ('The chain diff', await _inlineDiff(base, 'HEAD')),
          ('Ground rules', groundRules(worktree: ws.root, writes: false)),
          ('Lessons from earlier chains', lessonsFor(ws, reviewer)),
        ]),
      );
      state.addFindings('Q', o);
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
        ('Lessons from earlier chains', lessonsFor(ws, reviewer)),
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

  /// `git diff [from] [to]` without [_notReviewed], fenced.
  Future<String> _inlineDiff(String from, String to) async {
    final args = [
      from,
      to,
      '--',
      '.',
      for (final g in _notReviewed) ':(exclude,glob)$g',
    ];
    final diff = await repo.git.out(['diff', ...args]);
    if (diff.length <= _inlineLimit) return fenced(diff, 'diff');
    final stat = await repo.git.out(['diff', '--stat', ...args]);
    return 'Too large to inline (${diff.length} characters); read it with '
        '`git diff $from $to`, file by file.\n\n${fenced(stat)}';
  }

  /// A skeptic for each finding not yet challenged, saving after each.
  Future<void> challengeFindings(
    String stage,
    ReviewState state,
    void Function(ReviewState) save,
  ) async {
    final pending = state.findings.where((f) => !f.challenged).toList();
    if (pending.isEmpty) return;
    final base = await chainBase();
    for (final f in pending) {
      final v = await runFixed(
        key: 'review/$stage/${f.id}-skeptic',
        role: role('skeptic'),
        brief: sections([
          (
            '',
            'You are the **skeptic** for finding ${f.id} of the $stage '
                'review of chain $tag of **$topic**.',
          ),
          (
            'The finding',
            fenced(const JsonEncoder.withIndent('  ').convert(f.data), 'json'),
          ),
          (
            'Context',
            'Chain diff: `git diff $base..HEAD`. Plan Decisions: '
                '`${plan.dir}/plan.md`. Requirements: `${plan.requirements}`.',
          ),
          ('Ground rules', groundRules(worktree: ws.root, writes: false)),
        ]),
      );
      f
        ..refuted = v.structured?['refuted'] != false
        ..skeptic = '${v.structured?['reasoning'] ?? v.text}'
        ..challenged = true;
      save(state);
    }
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
    await github.review(pr!.number, body, [
      for (final f in state.confirmed)
        ReviewComment(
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
        ),
    ]);
  }

  Future<void> fixFinding(String stage, Finding f) async {
    log('  finding ${f.id}: ${f.title}');
    // An operator's commit after a halt on this finding resolves it, whichever
    // phase halted; the chain gate after the review verifies it.
    final hand = lastFor('review/$stage/${f.id}');
    if (hand?.phase == 'human') {
      log('  finding ${f.id}: resolved by hand in $hand');
      return;
    }
    final findingText = fenced(
      const JsonEncoder.withIndent('  ').convert(f.data),
      'json',
    );
    final pkg = f.package.isNotEmpty
        ? f.package
        : (Workspace.owningPackage(f.file) ?? '');
    final dir = pkg.isEmpty ? null : ws.packageDir(pkg);
    if (f.isCorrectness && !f.inTest && dir != null) {
      var pinSha = commits
          .where(
            (c) =>
                c.phase == 'review-pin' &&
                c.finding == f.id &&
                c.review == stage,
          )
          .map((c) => c.sha)
          .lastOrNull;
      if (pinSha == null) {
        final before = await repo.git.head();
        final r = await climb(
          key: 'review/$stage/${f.id}-pin',
          role: role('test-writer'),
          gate: ['pin', topic, dir, '--base=$before'],
          phase: 'pin',
          step: 'review/$stage/${f.id}',
          packages: dir,
          brief: (rung, failures, notes) => sections([
            (
              '',
              'You are the **test-writer** pinning review finding ${f.id} '
                  'of chain $tag of **$topic**. Rung $rung of 5.',
            ),
            (
              'Your task',
              'Add test(s) in `$dir/test/` that fail because of '
                  'this defect and will pass once it is fixed. Only test files; '
                  'no production code.',
            ),
            ('The finding', findingText),
            (
              'Ground rules',
              groundRules(
                worktree: ws.root,
                writes: true,
                selfCheck: 'pin $topic $dir --base=$before',
              ),
            ),
            ('Previous attempts', failuresSection(failures, rung)),
            (
              'Lessons from earlier chains',
              lessonsFor(ws, role('test-writer')),
            ),
          ]),
        );
        pinSha = await commitPhase(
          subject: 'test($topic): pin review finding ${f.id}',
          body: f.title,
          trailers: trailersFor(
            'review-pin',
            review: stage,
            finding: f.id,
            rung: r.rung,
          ),
          scope: CommitScope(
            allowed: (path) => path.startsWith('$dir/test/'),
            include: (c) => c.isTest,
            allowDeletes: false,
          ),
        );
      }
      final r = await climb(
        key: 'review/$stage/${f.id}-fix',
        role: role('implementer'),
        gate: ['pkg-green', topic, dir, '--since=$pinSha'],
        arbitrated: true,
        phase: 'green',
        step: 'review/$stage/${f.id}',
        packages: dir,
        brief: (rung, failures, notes) => sections([
          (
            '',
            'You are the **implementer** fixing review finding ${f.id} of '
                'chain $tag of **$topic**. Rung $rung of 5.',
          ),
          (
            'Your task',
            'A failing test now pins this defect (commit '
                '`${pinSha!.substring(0, 8)}`). Fix the code so every test in '
                '`$dir` passes. Tests are frozen.',
          ),
          ('The finding', findingText),
          (
            'Ground rules',
            groundRules(
              worktree: ws.root,
              writes: true,
              selfCheck: 'pkg-green $topic $dir --since=$pinSha',
            ),
          ),
          ('Previous attempts', failuresSection(failures, rung)),
          ('Lessons from earlier chains', lessonsFor(ws, role('implementer'))),
          ('Diagnosis of earlier failures', notes ?? ''),
        ]),
      );
      if (!r.passed) {
        throw Halt(
          'finding ${f.id}',
          'the implementer disputed a review pin',
          details: r.dispute!.text,
        );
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
        scope: CommitScope(
          allowed: (path) => path.startsWith('$dir/') || path == 'pubspec.lock',
        ),
      );
      return;
    }
    final head = await repo.git.head();
    final r = await climb(
      key: 'review/$stage/${f.id}-fix',
      role: role('fixer'),
      gate: ['quick', topic, '--since=$head'],
      phase: 'fix',
      step: 'review/$stage/${f.id}',
      brief: (rung, failures, notes) => sections([
        (
          '',
          'You are the **fixer** for review finding ${f.id} of chain $tag '
              'of **$topic**. Rung $rung of 5.',
        ),
        (
          'Your task',
          'Fix exactly this finding, in the repository\'s '
              'conventions. You may add tests or strengthen assertions; never '
              'delete or weaken one.',
        ),
        ('The finding', findingText),
        (
          'Ground rules',
          groundRules(
            worktree: ws.root,
            writes: true,
            selfCheck: 'quick $topic --since=$head',
          ),
        ),
        ('Previous attempts', failuresSection(failures, rung)),
        ('Lessons from earlier chains', lessonsFor(ws, role('fixer'))),
        ('Diagnosis of earlier failures', notes ?? ''),
      ]),
    );
    await commitPhase(
      subject: 'fix($topic): review finding ${f.id}',
      body: f.title,
      trailers: trailersFor(
        'review-fix',
        review: stage,
        finding: f.id,
        rung: r.rung,
      ),
      scope: const CommitScope(allowed: inAnyPackage),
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
    ws.write(plan.requirements, progressFor(ws.read(plan.requirements)));
    if (last) await _recordActuals();
    final added = await appendLessons();
    lessonsAdded = added;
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
    if (pr != null) {
      await github.editPr(
        pr!.number,
        body: await renderBody(
          'ready for review',
          narrative: await narrative(),
        ),
        addLabels: ['agent:ready'],
        removeLabels: ['agent:running', 'agent:halted'],
      );
      await github.markReady(pr!.number);
    }
    final feature = featureIssue;
    if (last && feature != null) {
      await board?.setStatus(feature, BoardStatus.inReview);
      await _commentDrift(feature);
    }
    await refreshFeaturePr();
    File(historyPath)
      ..parent.createSync(recursive: true)
      ..writeAsStringSync(
        '${jsonEncode({'topic': topic, 'chain': tag, 'tokens': ledger.usage.total, 'cost_usd': ledger.costUsd})}\n',
        mode: FileMode.append,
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
    final failures = failuresIn(ledger.read(), topic: topic, chain: tag);
    final finished = now();
    ws.write(
      '$dir/chain-$tag.md',
      chainRunNote(
        topic: topic,
        chain: tag,
        finished: finished,
        ledger: ledger,
        costTable: costReport(repo.templates, ledger, _started, finished),
        failures: failures,
      ),
    );
    final notes = Directory(ws.abs('$dir/chain-$tag'));
    if (notes.existsSync()) notes.deleteSync(recursive: true);
    failureNotes(
      topic: topic,
      chain: tag,
      finished: finished,
      failures: failures,
    ).forEach((name, text) => ws.write('$dir/chain-$tag/$name', text));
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
      end: now(),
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

  /// The drift report on the feature issue, from what wrap-up committed.
  Future<void> _commentDrift(int feature) async {
    final doc = ws.read(plan.requirements);
    final days = frontmatterNumber(doc, 'actual_days');
    final perDay = frontmatterNumber(doc, 'steps_per_day_actual');
    final steps = frontmatterNumber(doc, 'planned_steps');
    if (days == null || perDay == null || steps == null) return;
    await github.commentIssue(
      feature,
      driftReport(
        estimateSteps: frontmatterNumber(doc, 'estimate_steps')?.round(),
        estimateDays: frontmatterNumber(doc, 'estimate_days')?.round(),
        plannedSteps: steps.round(),
        plannedDays: frontmatterNumber(doc, 'planned_days')?.round() ?? 0,
        actual: Actuals(days: days, stepsPerDay: perDay),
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

  String _date() => now().toIso8601String().substring(0, 10);

  /// Lessons from this chain's disputes, hard phases and confirmed findings,
  /// appended per audience. Returns the entries added.
  Future<String> appendLessons() async {
    final disputes = _disputes();
    final hard = [
      for (final r in ledger.read())
        if (r['kind'] == 'pass' && ((r['rung'] as num?) ?? 0) >= 3)
          '${r['key']} needed rung ${r['rung']}: ${r['last_failure'] ?? ''}',
    ];
    final findings = [
      for (final stage in ['spec', 'quality'])
        if (File(paths.review(tag, stage)).existsSync())
          for (final f in ReviewState.fromJson(
            jsonDecode(File(paths.review(tag, stage)).readAsStringSync())
                as Map<String, Object?>,
          ).confirmed)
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
              '`implementer` (also lint-fixer and fixer), `reviewer`.',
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
    for (final e in entries) {
      final audience = '${e['audience']}';
      if (!lessonAudiences.contains(audience)) continue;
      final line = repo.templates.render('lesson', {
        'date': _date(),
        'what': '${e['what_went_wrong']}',
        'rule': '${e['rule']}',
        'topic': topic,
        'chain': tag,
        'pr_url': pr?.url ?? '',
      }).trim();
      final path = lessonsPath(audience);
      final doc = ws.exists(path) ? ws.read(path) : '# Lessons: $audience\n';
      ws.write(path, '${doc.trimRight()}\n$line\n');
      added.writeln('- $audience: ${e['rule']}');
    }
    for (final audience in lessonAudiences) {
      await capLessons(lessonsPath(audience));
    }
    return added.toString().trim();
  }

  /// Keeps a lessons file near [cap] entries by merging duplicates.
  Future<void> capLessons(String path, {int cap = 40}) async {
    if (!ws.exists(path)) return;
    final doc = ws.read(path);
    final entries = [
      for (final l in doc.split('\n'))
        if (l.startsWith('- ')) l,
    ];
    if (entries.length <= cap) return;
    final o = await runFixed(
      key: 'wrapup/lessons-merge',
      role: role('scribe'),
      brief: sections([
        (
          '',
          'This lessons file has ${entries.length} entries; the cap is '
              '$cap. Merge duplicates and near-duplicates, keep the most general '
              'wording and every distinct rule, and return the new list as '
              'markdown bullet lines in `text` (keep the `- **date** · … '
              '**Rule:** …` format, newest date of a merged group).',
        ),
        ('Entries', entries.join('\n')),
      ]),
    );
    final merged = [
      for (final l in '${o.structured?['text'] ?? ''}'.split('\n'))
        if (l.startsWith('- ')) l,
    ];
    if (merged.isEmpty || merged.length >= entries.length) return;
    final head = doc
        .split('\n')
        .takeWhile((l) => !l.startsWith('- '))
        .join('\n');
    ws.write(path, '${head.trimRight()}\n${merged.join('\n')}\n');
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

  Future<void> refreshFeaturePr() async {
    final feature = await github.findPr(head: featBranch, base: 'dev');
    if (feature == null) return;
    final lines = <String>[];
    for (final c in plan.chains) {
      final cp = await github.findPr(head: chainBranch(topic, c.tag));
      final done = cp?.merged ?? false;
      final state = cp == null
          ? 'not started'
          : cp.merged
          ? 'merged'
          : cp.isDraft
          ? 'running'
          : 'ready for review';
      lines.add(
        '- [${done ? 'x' : ' '}] ${c.tag} ${titleOfChain(c)} — '
        '${cp == null ? state : '${cp.url} ($state)'}',
      );
    }
    await github.editPr(
      feature.number,
      body: renderFeaturePr(
        ws,
        repo.templates,
        topic,
        featureIssue,
        lines.join('\n'),
      ),
    );
  }

  // ----------------------------------------------------------------- halt

  Future<void> reportHalt(Halt h) async {
    final report = repo.templates.render('halt-report', {
      'where': h.where,
      'reason': h.reason,
      'details': h.details,
      'branch': branch,
      'worktree': ws.root,
      'topic': topic,
      'chain': tag,
      'step': h.step.isEmpty ? '<CC-SS or goal/…>' : h.step,
      'ledger': paths.ledger(tag),
    });
    log('⛔ halted at ${h.where}: ${h.reason}');
    ledger.append({
      'kind': 'halt',
      'where': h.where,
      'reason': h.reason,
      'step': h.step,
    });
    // A halt ends the phase: a re-run after a human fix starts from its gate,
    // not by resuming the agent that failed.
    InProgress.clear(paths.inProgress);
    if (pr != null) {
      try {
        await github.commentPr(pr!.number, report);
        await github.editPr(
          pr!.number,
          body: await renderBody('halted at ${h.where}'),
          addLabels: ['agent:halted'],
          removeLabels: ['agent:running'],
        );
      } on GateError catch (e) {
        log('  (could not update the PR: ${e.message})');
      }
    }
    stdout.writeln(report);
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
    final issue = await github.createIssue(
      title: '[$topic] Spec defect in ${s.id}: ${s.title}',
      body: body,
      labels: ['spec-defect'],
      assignMe: true,
    );
    if (featureIssue != null) {
      await github.addSubIssue(featureIssue!, issue.number);
    }
    log('  spec-defect issue: ${issue.url}');
  }

  Future<String> blobUrl(String path) async {
    final remote = await repo.git.out(['remote', 'get-url', 'origin']);
    final m = RegExp(r'github\.com[:/]([^/]+)/(.+?)(\.git)?$')
        .firstMatch(remote);
    if (m == null) return path;
    return 'https://github.com/${m[1]}/${m[2]}/blob/$branch/$path';
  }

  // ------------------------------------------------------------- the ladder

  /// Where a non-arbitrated agent's dispute rides on its failed gate result.
  static const _disputeKey = 'agent_dispute';

  /// Same-session retries per rung: after a failed gate the agent is resumed
  /// with the result, keeping its context, before the ladder escalates.
  static const sessionRetries = 2;

  /// Runs [role] up the ladder until [gate] passes. Resumes an interrupted
  /// session for [key] first. [prior] failures are fed to rung 1.
  ///
  /// A `test_dispute` goes back to the caller when [arbitrated]; otherwise it
  /// is fed to the next rung, and a second dispute in a row halts: two agents
  /// agreeing the gate can't pass beats three more rungs and a diagnosis.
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
    int startRung = 1,
    String packages = '',
    bool arbitrated = false,
    Halt? Function(GateOutcome g)? haltIf,
  }) async {
    final failures = [...prior];
    var disputed = false;
    void disputeOrClimb() {
      final dispute = failures.last.json[_disputeKey];
      if (dispute != null && disputed) {
        throw Halt(
          key,
          'two agents in a row dispute the gate',
          details: [
            '$dispute',
            'Last gate result:',
            fenced(failures.last.feedback, 'json'),
          ].join('\n\n'),
          step: step,
        );
      }
      disputed = dispute != null;
    }

    if (gateFirst) {
      log('  $key: re-running the gate after a human fix');
      final g = await runGate(gate, key: key);
      if (g.ok) return LadderResult(0);
      final halt = haltIf?.call(g);
      if (halt != null) throw halt;
      failures.add(g);
    }
    var from = startRung;
    var attempt = 0;
    final record = InProgress.load(paths.inProgress);
    if (record != null && record.key == key && record.role == role.name) {
      final rung = ladder[record.rung - 1];
      log(
        '  $key: resuming ${role.name} (rung ${rung.number}) session ${record.session}',
      );
      attempt = record.attempt;
      final spec = _spec(
        role,
        rung,
        key,
        phase,
        step,
        record.session,
        packages,
        '',
      );
      final r = await _attempt(
        spec.resumed(
          'You were interrupted. Continue your task exactly where you left off.',
        ),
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
      from = record.rung + 1;
    }
    for (final rung in ladder.skip(from - 1)) {
      attempt++;
      final notes = rung.number == 5 ? await diagnose(key, failures) : null;
      final session = _uuid();
      final text = brief(rung.number, failures, notes);
      File(paths.brief(session))
        ..parent.createSync(recursive: true)
        ..writeAsStringSync(text);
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
        '  $key: ${role.name} rung ${rung.number} (${rung.model} ${rung.effort})',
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
      disputeOrClimb();
    }
    throw Halt(
      key,
      'the gate still fails after all 5 rungs',
      details: [
        'Last gate result:',
        fenced(failures.last.feedback, 'json'),
        if (failures.last.report != null)
          'Full report: `${failures.last.report}`',
      ].join('\n\n'),
      step: step,
    );
  }

  /// One rung: the agent's run, the gate, and up to [sessionRetries] resumes
  /// of the same session with the failure. Null when the gate still fails
  /// (its last result is added to [failures]).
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
    var current = spec;
    for (var retry = 0; ; retry++) {
      final o = await runAgent(
        current,
        key: key,
        rung: rung.number,
        attempt: attempt,
      );
      final disputes = o.status == 'test_dispute';
      if (disputes && arbitrated) {
        return LadderResult(rung.number, dispute: o);
      }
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
      if (o.status == 'blocked') {
        g.json['agent_blocked'] = o.structured?['notes'] ?? o.text;
      }
      if (disputes) {
        g.json[_disputeKey] = [
          o.structured?['summary'],
          o.structured?['notes'],
        ].whereType<String>().join('\n\n');
      }
      final canResume =
          retry < sessionRetries &&
          !disputes &&
          o.status != 'blocked' &&
          o.subtype != 'error_max_turns';
      if (!canResume) {
        failures.add(g);
        return null;
      }
      log(
        '  $key: gate failed — resuming the same session (${retry + 1}/$sessionRetries)',
      );
      current = spec.resumed(
        [
          'The workflow ran `agentctl ${gate.join(' ')}` and it fails:',
          fenced(g.feedback, 'json'),
          if (g.report != null) 'Full report: `${g.report}` — read it.',
          if (gate.first == 'goal' || gate.first == 'chain-gate')
            'Don\'t re-run this gate yourself (it takes minutes); check the '
                'affected packages\' tests instead.',
          'Keep working until it passes, then return your structured result. '
              'If a test itself is wrong, return status `test_dispute`; if you '
              'cannot proceed, return `blocked` and say why.',
        ].join('\n\n'),
      );
    }
  }

  LadderResult _passed(String key, int rung, List<GateOutcome> failures) {
    ledger.append({
      'kind': 'pass',
      'key': key,
      'rung': rung,
      if (failures.isNotEmpty) 'last_failure': failures.last.summary,
    });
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
    maxTurns: role.onLadder ? rung.maxTurns : role.maxTurns,
    sessionId: session,
    prompt: prompt,
    systemPrompt: ws.read(role.promptFile),
    settingsFile: paths.settings(role.name),
    schema: role.schema,
    tools: role.tools,
    resume: resume,
    env: {
      'AGENT_ROLE': role.name,
      'AGENT_PHASE': phase,
      'AGENT_STEP': step,
      'AGENT_KEY': key,
      'AGENT_PACKAGES': packages,
      'AGENT_CONTEXT_FILE': paths.brief(session),
    },
  );

  /// One run of a fixed-model role (reviewers, skeptic, arbiter, scribes).
  Future<AgentOutcome> runFixed({
    required String key,
    required Role role,
    required String brief,
  }) async {
    final record = InProgress.load(paths.inProgress);
    final resume =
        record != null && record.key == key && record.role == role.name;
    final session = resume ? record.session : _uuid();
    if (!resume) {
      File(paths.brief(session))
        ..parent.createSync(recursive: true)
        ..writeAsStringSync(brief);
    }
    log('  $key: ${role.name} (${role.model} ${role.effort})');
    final spec = _spec(
      role,
      ladder.first,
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
    final o = await runAgent(spec, key: key, rung: 0, attempt: 1);
    InProgress.clear(paths.inProgress);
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
    final o = await runFixed(
      key: '${s.id}/green/arbiter',
      role: role('arbiter'),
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
        ('Ground rules', groundRules(worktree: ws.root, writes: false)),
        ('', stepContext(ws, plan, s, role('arbiter'))),
      ]),
    );
    log('  arbiter: ${o.structured!['verdict']}');
    return o.structured!;
  }

  /// Rung 5's reviewer notes: a read-only Opus diagnosis of rungs 1–4.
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
        ('Gate failures', failuresSection(failures, 5)),
        ('Ground rules', groundRules(worktree: ws.root, writes: false)),
      ]),
    );
    return '${o.structured!['notes']}';
  }

  // ------------------------------------------------ agents, gates, commits

  Future<AgentOutcome> runAgent(
    AgentSpec spec, {
    required String key,
    required int rung,
    required int attempt,
  }) async {
    // Before the launch, not after: a finished agent's work is always used.
    _checkBudget(key);
    InProgress(
      chain: tag,
      key: key,
      role: spec.role,
      rung: rung < 1 ? 1 : rung,
      attempt: attempt,
      session: spec.sessionId,
      model: spec.model,
      effort: spec.effort,
    ).save(paths.inProgress);
    var current = spec;
    var transientRetries = 0;
    while (true) {
      final o = await runner.run(current);
      ledger.append({
        'kind': 'agent',
        'key': key,
        'role': spec.role,
        'rung': rung,
        'attempt': attempt,
        'model': spec.model,
        'effort': spec.effort,
        'session': o.sessionId,
        'subtype': o.subtype,
        'status': o.status,
        'turns': o.turns,
        'duration_ms': o.durationMs,
        'usage': o.usage.toJson(),
        'cost_usd': o.costUsd,
        if (o.denials.isNotEmpty) 'denials': o.denials.take(10).toList(),
      });
      log(
        '    ${o.subtype} · ${o.turns} turns · ${o.usage.total} tokens'
        '${o.status == null ? '' : ' · ${o.status}'}',
      );
      final limited = o.rateLimitedUntil;
      final limitText = RegExp(
        r"hit your .*limit|usage limit",
        caseSensitive: false,
      ).hasMatch(o.text);
      if ((limited != null || limitText) &&
          (o.isError || o.subtype == 'crash' || limitText)) {
        final until = limited ?? now().add(const Duration(minutes: 15));
        var wait = until.difference(now()) + const Duration(seconds: 90);
        if (wait < const Duration(minutes: 1)) {
          wait = const Duration(minutes: 1);
        }
        log('  ⏸ usage limit — sleeping until ${now().add(wait).toLocal()}');
        ledger.append({'kind': 'sleep', 'key': key, 'seconds': wait.inSeconds});
        await sleep(wait);
        current = spec.resumed(
          'You were paused by a usage limit. Continue exactly where you left off.',
        );
        continue;
      }
      if ((o.transient || o.subtype == 'crash') && transientRetries < 4) {
        transientRetries++;
        final wait = Duration(
          seconds: 30 * transientRetries * transientRetries,
        );
        log(
          '  ↻ ${o.apiErrorStatus ?? o.subtype} — retrying in ${wait.inSeconds}s',
        );
        await sleep(wait);
        current = spec.resumed(
          'The previous request failed. Continue exactly where you left off.',
        );
        continue;
      }
      return o;
    }
  }

  void _checkBudget(String key) {
    final budget = tokenBudget(historyPath);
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
  static int? tokenBudget(String historyPath) {
    final f = File(historyPath);
    if (!f.existsSync()) return null;
    final totals = [
      for (final l in f.readAsLinesSync())
        if (l.trim().isNotEmpty)
          ((jsonDecode(l) as Map<String, Object?>)['tokens']! as num).toInt(),
    ]..sort();
    if (totals.length < 2) return null;
    final mid = totals.length ~/ 2;
    final median = totals.length.isOdd
        ? totals[mid]
        : (totals[mid - 1] + totals[mid]) ~/ 2;
    return median * budgetFactor;
  }

  /// Runs gate [args], recording [key], the unit of work, in the ledger.
  Future<GateOutcome> runGate(List<String> args, {String key = ''}) async {
    if (dependenciesStale(ws)) {
      log('    (a pubspec changed: resolving dependencies before the gate)');
      await resolveDependencies();
    }
    var g = await _gateOnce(args, key);
    if (!g.ok && offlineFailure(g)) {
      log(
        '    gate ${args.first} hit an infrastructure failure (pub.dev '
        'unreachable); resolving dependencies and running it again',
      );
      await resolveDependencies();
      await sleep(const Duration(seconds: 30));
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

  /// A gate that failed resolving packages rather than on the code: the
  /// sandbox is offline, so pub reaching for pub.dev means stale resolution.
  static bool offlineFailure(GateOutcome g) =>
      _offline.hasMatch(g.raw) || _offline.hasMatch(jsonEncode(g.json));

  static final _offline = RegExp(
    r"Failed host lookup: '?pub\.dev|pub\.dev/api/|"
    r'Got socket error trying to find package',
  );

  Future<GateOutcome> _gateOnce(List<String> args, String key) async {
    final started = DateTime.now();
    var g = await gates.run(args);
    if (g.exitCode < 0 || g.exitCode == 137) {
      log(
        '    gate ${args.first} was killed (exit ${g.exitCode}); running it again',
      );
      g = await gates.run(args);
    }
    ledger.append({
      'kind': 'gate',
      'gate': args.join(' '),
      if (key.isNotEmpty) 'key': key,
      'ok': g.ok,
      'exit': g.exitCode,
      'summary': g.summary,
      'seconds': DateTime.now().difference(started).inSeconds,
    });
    log('    gate ${args.first}: ${g.ok ? '✔' : '✘'} ${g.summary}');
    return g;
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
  ).save(paths.inProgress);

  Future<String> commitPhase({
    required String subject,
    required Map<String, String> trailers,
    required CommitScope scope,
    String body = '',
  }) async {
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
    final sha = await repo.commit(
      subject: subject,
      body: body,
      trailers: trailers,
      scope: scope,
    );
    InProgress.clear(paths.inProgress);
    await refreshCommits();
    if (!await repo.push(branch)) {
      log('  (push failed; the next push carries it)');
    }
    return sha;
  }

  Map<String, Object?> _disputes() {
    final f = File(paths.disputes);
    if (!f.existsSync()) return {};
    final all = jsonDecode(f.readAsStringSync()) as Map<String, Object?>;
    return ((all[tag] as Map?) ?? {}).cast<String, Object?>();
  }

  void _saveDisputes(Map<String, Object?> chainDisputes) {
    final f = File(paths.disputes);
    final all = f.existsSync()
        ? (jsonDecode(f.readAsStringSync()) as Map<String, Object?>)
        : <String, Object?>{};
    all[tag] = chainDisputes;
    f.writeAsStringSync(jsonEncode(all));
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
          for (final stage in ['spec', 'quality'])
            if (File(paths.review(tag, stage)).existsSync())
              stage: ReviewState.fromJson(
                jsonDecode(File(paths.review(tag, stage)).readAsStringSync())
                    as Map<String, Object?>,
              ),
        },
        chainIssue: chainIssue?.number,
        featureIssue: featureIssue,
        featureBranch: featBranch,
        narrative: narrative,
        lessons: lessonsAdded,
        goldens: await goldenLinks(),
        bench: File(paths.bench(tag)).existsSync()
            ? jsonDecode(File(paths.bench(tag)).readAsStringSync())
                  as Map<String, Object?>
            : null,
        started: _started,
        now: now(),
      );

  Future<void> updateBody(String status) async {
    if (pr == null) return;
    try {
      await github.editPr(pr!.number, body: await renderBody(status));
    } on GateError catch (e) {
      log('  (could not update the PR body: ${e.message})');
    }
  }
}

/// pub leaves `pubspec.lock` and the package config untouched when the
/// resolution didn't change, and `dart run` re-resolves (online) while a
/// pubspec is newer than the lock or the lock newer than the config. After a
/// successful get the resolution is current, so say so.
void markResolved(Workspace ws) {
  final now = DateTime.now();
  for (final f in [
    'pubspec.lock',
    '.dart_tool/package_config.json',
    '.dart_tool/package_graph.json',
  ]) {
    final file = File(ws.abs(f));
    if (file.existsSync()) file.setLastModifiedSync(now);
  }
}

/// True when a pubspec or the lock is newer than the resolved package config
/// — pub's own rule for re-resolving, which a gate sandbox without network
/// can't do.
bool dependenciesStale(Workspace ws) {
  final config = File(ws.abs('.dart_tool/package_config.json'));
  if (!config.existsSync()) return true;
  final resolved = config.lastModifiedSync();
  final specs = [
    File(ws.abs('pubspec.yaml')),
    File(ws.abs('pubspec.lock')),
    for (final dir in ['packages', 'apps'])
      if (Directory(ws.abs(dir)).existsSync())
        for (final pkg in Directory(
          ws.abs(dir),
        ).listSync().whereType<Directory>())
          File('${pkg.path}/pubspec.yaml'),
    for (final member in _workspaceMembers(ws))
      File(ws.abs('$member/pubspec.yaml')),
  ];
  return specs.any(
    (f) => f.existsSync() && f.lastModifiedSync().isAfter(resolved),
  );
}

/// The root pubspec's `workspace:` entries — `tool/agentctl` is one, outside
/// `packages/` and `apps/`.
List<String> _workspaceMembers(Workspace ws) {
  if (!ws.exists('pubspec.yaml')) return const [];
  final root = loadYaml(ws.read('pubspec.yaml'));
  final members = root is YamlMap ? root['workspace'] : null;
  return members is YamlList ? [for (final m in members) '$m'] : const [];
}

String _lower(String s) => s.isEmpty ? s : s[0].toLowerCase() + s.substring(1);

String _type(Step s) {
  final m = RegExp(r'^(\w+)').firstMatch(s.commit);
  return m?[1] ?? 'feat';
}

String _uuid() {
  final r = Random.secure();
  final b = List<int>.generate(16, (_) => r.nextInt(256));
  b[6] = (b[6] & 0x0f) | 0x40;
  b[8] = (b[8] & 0x3f) | 0x80;
  String hex(int from, int to) => b
      .sublist(from, to)
      .map((x) => x.toRadixString(16).padLeft(2, '0'))
      .join();
  return '${hex(0, 4)}-${hex(4, 6)}-${hex(6, 8)}-${hex(8, 10)}-${hex(10, 16)}';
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
