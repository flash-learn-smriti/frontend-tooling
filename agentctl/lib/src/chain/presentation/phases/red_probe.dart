import 'package:agentctl/src/agents/domain/agent_env.dart';
import 'package:agentctl/src/agents/domain/agent_runner.dart';
import 'package:agentctl/src/agents/domain/brief_fragments.dart';
import 'package:agentctl/src/agents/domain/roles.dart' show Role, Rung, role;
import 'package:agentctl/src/agents/domain/step_brief.dart';
import 'package:agentctl/src/chain/domain/entities/run_context.dart';
import 'package:agentctl/src/chain/domain/entities/run_state.dart';
import 'package:agentctl/src/chain/domain/ledger.dart';
import 'package:agentctl/src/chain/domain/run_env.dart';
import 'package:agentctl/src/chain/domain/state_paths.dart';
import 'package:agentctl/src/chain/presentation/run/run_access.dart';
import 'package:agentctl/src/core/failure_bridge.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/gates/domain/probe_gate.dart';
import 'package:agentctl/src/gates/domain/step_context.dart';
import 'package:agentctl/src/plan/domain/entities/step.dart';
import 'package:agentctl/src/plan/domain/spec_text.dart';
import 'package:agentctl/src/workspace/domain/file_store.dart';
import 'package:agentctl/src/workspace/domain/host_environment.dart';
import 'package:agentctl/src/workspace/domain/process_control.dart';
import 'package:agentctl/src/workspace/domain/repo.dart' show Halt;
import 'package:agentctl/src/workspace/domain/repositories/git_repository_interface.dart';
import 'package:agentctl/src/workspace/domain/state_file.dart';
import 'package:agentctl/src/workspace/domain/tree_copier.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:injectable/injectable.dart';
import 'package:path/path.dart' as p;

class _NoHostEnvironment implements HostEnvironment {
  const _NoHostEnvironment();

  @override
  String? operator [](String key) => null;

  @override
  Map<String, String> get all => const <String, String>{};
}

@LazySingleton(scope: 'run')
class RedProbe with RunAccess {
  RedProbe({
    required this.ctx,
    required this.store,
    required this.ws,
    required this.runnerFor,
    required this.ledger,
    this.git,
    this.host,
    this.copier,
    this.control,
  });

  @override
  final RunContext ctx;
  @override
  final RunStateStore store;
  final Workspace ws;
  final AgentRunnerFor runnerFor;
  final GitRepositoryInterface? git;
  final HostEnvironment? host;
  final TreeCopier? copier;
  final ProcessControl? control;
  int _crashes = 0;
  final Ledger ledger;

  static const List<String> _resolutionFiles = <String>[
    '.dart_tool/package_config.json',
    '.dart_tool/package_graph.json',
    '.dart_tool/native_assets.yaml',
    '.dart_tool/version',
    '.dart_tool/pub/workspace_ref.json',
  ];

  static Iterable<String> _resolutionOf(Iterable<String> tracked) sync* {
    for (final String rel in tracked) {
      if (p.posix.basename(rel) != 'pubspec.yaml') {
        continue;
      }
      final String dir = p.posix.dirname(rel);
      for (final String file in _resolutionFiles) {
        yield p.posix.normalize(p.posix.join(dir, file));
      }
    }
  }

  Future<List<Map<String, String>>> run(Step s) async {
    final GitRepositoryInterface repo =
        git ?? (throw StateError('RedProbe has no git repository'));
    final String state = ws.files.createTemp('agentctl_probe_').orThrow();
    try {
      final String worktree = p.posix.join(state, 'worktree');
      await _copyTree(repo, worktree);
      final Workspace scratch = Workspace(
        worktree,
        ws.shell,
        files: ws.files,
        gitDir: ws.gitDir,
      );
      final StatePaths paths = StatePaths(state, files: ws.files)..ensure();
      if (!await _implement(s, scratch, paths)) {
        return const <Map<String, String>>[];
      }
      return await _wrongReasons(s, scratch, repo);
    } finally {
      ws.files.delete(state, recursive: true);
    }
  }

  Future<void> _copyTree(GitRepositoryInterface repo, String to) async {
    ws.files.createDir(to).orThrow();
    final List<String> rels = await _sourceFiles(repo);
    final TreeCopier? bulk = copier;
    if (bulk != null && await bulk.available()) {
      if ((await bulk.copy(ws.root, rels, to)).isRight()) {
        return;
      }
    }
    _copyEach(rels, to);
  }

  Future<List<String>> _sourceFiles(GitRepositoryInterface repo) async {
    final List<String> tracked = (await repo.listFiles(const <String>[]))
        .orThrow();
    final Set<String> rels = <String>{
      ...tracked,
      ..._resolutionOf(<String>['pubspec.yaml', ...tracked]),
    };
    return <String>[
      for (final String rel in rels)
        if (const <EntryType>{
          EntryType.file,
          EntryType.link,
        }.contains(ws.files.type(ws.abs(rel), followLinks: false)))
          rel,
    ];
  }

  void _copyEach(List<String> rels, String to) {
    final Set<String> madeDirs = <String>{};
    for (final String rel in rels) {
      final String dst = p.posix.join(to, rel);
      final String dir = p.posix.dirname(dst);
      if (madeDirs.add(dir)) {
        ws.files.createDir(dir).orThrow();
      }
      ws.files.copy(ws.abs(rel), dst).orThrow();
    }
  }

  Future<bool> _implement(Step s, Workspace scratch, StatePaths paths) async {
    final Role prober = role('prober');
    final Rung rung =
        ladderConfig.rungs[ladderConfig.startRung(prober.name) - 1];
    final Role implementer = role('implementer');
    final StepBrief context = stepContext(
      scratch,
      plan,
      s,
      implementer,
      budgets: budgets,
    );
    final String text = sections(<(String, String)>[
      (
        '',
        'You are the **implementer** for step ${s.id} (probe) of **$topic**, '
            'chain $tag.',
      ),
      (
        'Your task',
        'This is a throwaway probe, not the real work: write the simplest '
            "implementation of the step's **Do** bullets in the `lib/` files it "
            'names, so its tests can run. Never edit a test file, never commit, '
            'and return `done` once the code compiles.',
      ),
      ('Ground rules', groundRules(worktree: scratch.root, writes: true)),
      ('', context.text),
    ]);
    final String systemPrompt = scratch.exists(implementer.promptFile)
        ? scratch.read(implementer.promptFile)
        : '';
    final AgentRunner runner = runnerFor(
      worktree: scratch.root,
      baseEnv: agentBaseEnv(
        sdk,
        commonEnv(
          topic: topic,
          chain: chainNumber,
          worktree: scratch.root,
          sdk: sdk,
          paths: paths,
          selfHosting: selfHosting,
        ),
        host: host ?? const _NoHostEnvironment(),
      ),
      transcriptPath: paths.log,
    );
    final String key = '${s.id}/probe';
    final String launchId = uuid();
    final String sessionId = uuid();
    final AgentSpec spec = AgentSpec(
      role: prober.name,
      model: prober.model ?? rung.model,
      effort: prober.effort ?? rung.effort,
      maxTurns: budgets.maxTurns,
      tokenLimit: budgets.runTokens,
      sessionId: sessionId,
      prompt: '$text\n\n---\nWhen you are done, return your structured result.',
      systemPrompt: systemPrompt,
      replaceSystemPrompt: budgets.systemPrompt == 'replace',
      settingsFile: paths.settings(prober.name),
      schema: implementer.schema,
      tools: prober.tools,
      env: <String, String>{
        'AGENT_ROLE': prober.name,
        'AGENT_PHASE': 'probe',
        'AGENT_STEP': s.id,
        'AGENT_KEY': key,
        'AGENT_PACKAGES': '',
      },
    );
    ledger.record(
      LedgerRow.launch(
        key: key,
        role: spec.role,
        rung: rung.number,
        attempt: 1,
        model: spec.model,
        effort: spec.effort,
        session: sessionId,
        launch: launchId,
      ),
    );
    await _writeSettings(scratch, paths);
    final AgentOutcome o = await runner.run(spec).orThrow();
    ledger.record(
      LedgerRow.agent(
        launch: launchId,
        key: key,
        role: spec.role,
        rung: rung.number,
        attempt: 1,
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
    if (o.subtype != 'crash' && !(o.isError && o.turns == 0)) {
      return true;
    }
    _crashes++;
    final String message =
        'prober crashed (${o.subtype}, ${o.turns} turns); '
        'the probe was skipped';
    ledger.record(LedgerRow.warning(where: key, message: message));
    if (_crashes >= 2) {
      throw Halt(
        key,
        'prober crashed twice in this chain ($message); fix the probe launch',
        step: s.id,
      );
    }
    return false;
  }

  Future<void> _writeSettings(Workspace scratch, StatePaths paths) async {
    final GitRepositoryInterface? repo = git;
    final HostEnvironment? env = host;
    final ProcessControl? processes = control;
    if (repo == null ||
        env == null ||
        processes == null ||
        env['HOME'] == null) {
      writeAtomic(paths.settings('prober'), '{}', files: ws.files);
      return;
    }
    writeSettings(
      paths,
      await sandboxLayout(
        scratch,
        sdk,
        control: processes,
        host: env,
        git: repo,
        gitRoot: ws.root,
      ),
      files: ws.files,
      selfHosting: selfHosting,
    );
  }

  Future<List<Map<String, String>>> _wrongReasons(
    Step s,
    Workspace scratch,
    GitRepositoryInterface repo,
  ) async {
    final Stopwatch watch = Stopwatch()..start();
    final GateResult g = await probeRed(
      await StepContext.load(scratch, topic, s.id, git: repo),
    );
    ledger.record(
      LedgerRow.gate(
        gate: 'probe',
        key: '${s.id}/probe',
        ok: g.ok,
        exit: g.ok ? 0 : 1,
        summary: g.summary,
        seconds: watch.elapsed.inSeconds,
      ),
    );
    final Object? missing = g.data['display_unavailable'];
    if (missing is List && missing.isNotEmpty) {
      throw Halt('${s.id}/probe', g.summary, step: s.id);
    }
    return <Map<String, String>>[
      for (final Object? w
          in (g.data['wrong_reason'] as List<Object?>?) ?? const <Object?>[])
        (w! as Map<Object?, Object?>).cast<String, String>(),
    ];
  }
}
