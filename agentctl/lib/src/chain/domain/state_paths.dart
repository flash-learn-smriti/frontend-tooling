import 'dart:convert';
import 'dart:io' show pid;

import 'package:agentctl/src/core/failure_bridge.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/workspace/domain/file_store.dart';
import 'package:agentctl/src/workspace/domain/host_environment.dart';
import 'package:path/path.dart' as p;

import '../../workspace/domain/shell.dart';
import '../../workspace/domain/state_file.dart';

/// Where the orchestrator keeps what agents must not touch: the ledger, the
/// in-progress record, per-launch settings and briefs, and the compiled gate
/// binary. It lives outside the worktree, so the sandbox hides it from agents.
class StatePaths {
  StatePaths(this.dir, {required this.files});

  factory StatePaths.forTopic(
    String topic, {
    required HostEnvironment host,
    required FileStore files,
  }) => StatePaths(p.join(_base(host), 'agentctl', topic), files: files);

  static String _base(HostEnvironment host) {
    final env = host.all;
    return env['XDG_STATE_HOME'] ?? p.join(_home(env), '.local', 'state');
  }

  /// Machine-wide file of finished chains' token totals, for the budget.
  static String history({required HostEnvironment host}) =>
      p.join(_base(host), 'agentctl', 'chain-totals.jsonl');

  /// The recorded hashes of a Flutter [version]'s executables (`verifySdk`).
  static String sdkManifest(String version, {required HostEnvironment host}) =>
      p.join(_base(host), 'agentctl', 'sdk-manifest-$version.json');

  /// Held by the one chain run on this machine (W42).
  static String machineLock({required HostEnvironment host}) =>
      p.join(_base(host), 'agentctl', 'machine.lock');

  final String dir;
  final FileStore files;

  String ledger(String chain) => p.join(dir, 'chain-$chain.jsonl');

  /// The run note of a chain that has not wrapped up: the same note the
  /// wrap-up commits, kept here because a halt cannot commit docs mid-step.
  /// `feature-finish` saves it before this directory goes.
  String runNote(String chain) => p.join(dir, 'runs', 'chain-$chain.md');
  String get inProgress => p.join(dir, 'current.json');
  String get runLock => p.join(dir, 'run.lock');

  /// The last non-infrastructure halt of [chain]: what it was about and what
  /// the tree looked like, so a re-run with nothing changed stops at once.
  String halt(String chain) => p.join(dir, 'halt-$chain.json');

  /// Exists while a GitHub write that is only for show failed, so the next
  /// run starts with a sync.
  String get needsSync => p.join(dir, 'needs-sync');

  /// What the run is doing, for `agentctl status`.
  String get status => p.join(dir, 'status.json');
  String get binDir => p.join(dir, 'bin');

  /// What the chain gate remembers of the packages that passed (`gate_cache.dart`).
  /// The gate sandbox binds it read-write: the gate binary writes it, and the
  /// tests it runs could too, so it only ever speeds the gate up.
  String get gateCacheDir => p.join(dir, 'gate-cache');
  String get agentctlBin => p.join(binDir, 'agentctl');

  /// The gate sandbox script and the hooks, as committed at HEAD when the run
  /// started, or under self hosting as at the trusted root: the orchestrator
  /// never executes a script from the worktree.
  String get toolingDir => p.join(dir, 'tooling');
  String get runSh => p.join(toolingDir, 'run.sh');

  /// The self-hosting run's checkout of the merge-base with `origin/dev`, and
  /// the gate binary compiled there; `tool/agentctl_trusted.sh` prepares both.
  String get trustedDir => p.join(dir, 'trusted');
  String get trustedBin => p.join(dir, 'trusted-bin', 'agentctl');

  String settings(String role) => p.join(dir, 'settings', '$role.json');
  String brief(String session) => p.join(dir, 'briefs', '$session.md');

  /// The files [brief] holds whole, one absolute path per line: `pre_read.sh`
  /// refuses a `Read` of them.
  String inlined(String session) => p.join(dir, 'briefs', '$session.inlined');

  /// Writes [text] as the brief of [session], and [inlined] beside it.
  void writeBrief(String session, String text, List<String> inlined) {
    writeAtomic(brief(session), text, files: files);
    writeAtomic(
      this.inlined(session),
      [for (final f in inlined) '$f\n'].join(),
      files: files,
    );
  }

  String log(String session) => p.join(dir, 'logs', '$session.jsonl');
  String get stopDir => p.join(dir, 'stop');
  String review(String chain, String stage) =>
      p.join(dir, 'review', 'chain-$chain-$stage.json');
  String get disputes => p.join(dir, 'disputes.json');

  /// The test names and paths a review finding's fix may remove, for the quick
  /// gate. Under [binDir]: the gate sandbox binds that directory read-only and
  /// nothing else of the state dir, so an agent can't write it.
  String allowRemoved(String chain, String finding) =>
      p.join(binDir, 'allow-removed-$chain-$finding.json');
  String bench(String chain) => p.join(dir, 'bench', 'chain-$chain.json');

  void ensure() {
    for (final d in [
      'settings',
      'briefs',
      'logs',
      'stop',
      'review',
      'bin',
      'gate-cache',
      'tooling',
    ]) {
      files.createDir(p.join(dir, d)).orThrow();
    }
  }
}

String _home(Map<String, String> env) =>
    env['HOME'] ?? (throw GateError('HOME is not set'));

/// The Flutter SDK root with symlinks resolved. The sandbox doesn't follow
/// mise's `latest` symlink, so agents and gates get the real path on PATH.
/// Asked of `flutter` itself: the first `flutter` on PATH may be a shim or a
/// wrapper (mise, snap, the AUR package) living outside the SDK.
Future<String> resolveFlutterSdk(
  Shell shell, {
  required HostEnvironment host,
  required FileStore files,
}) async {
  final override = host['AGENT_FLUTTER_SDK'];
  final String root;
  if (override != null && override.isNotEmpty) {
    root = override;
  } else {
    final r = await shell.run('flutter', ['--version', '--machine']);
    root =
        (r.ok ? flutterRootFrom(r.stdout) : null) ??
        (throw GateError(
          'could not ask flutter for its SDK root (is it on PATH?):\n'
          '${tail(r.output, 10)}',
        ));
  }
  final resolved = files.resolveLinks(root).orThrow();
  final problem = flutterSdkProblem(resolved, files: files);
  if (problem != null) {
    throw GateError(
      'Flutter SDK $resolved: $problem. The sandboxes need a plain, '
      'writable SDK (a mise or git install); point AGENT_FLUTTER_SDK at one.',
    );
  }
  return resolved;
}

/// `flutterRoot` from `flutter --version --machine`, which may print a banner
/// before the JSON.
String? flutterRootFrom(String output) {
  final start = output.indexOf('{');
  if (start < 0) return null;
  try {
    final json = jsonDecode(output.substring(start));
    return json is Map ? json['flutterRoot'] as String? : null;
  } on FormatException {
    return null;
  }
}

/// Why [root] can't serve as the sandboxes' SDK, or null. Flutter writes its
/// own `bin/cache` on every call (finding 4).
String? flutterSdkProblem(String root, {required FileStore files}) {
  if (!files.exists(p.join(root, 'bin', 'flutter'))) {
    return 'no bin/flutter';
  }
  final cache = p.join(root, 'bin', 'cache');
  if (!files.exists(p.join(cache, 'dart-sdk'))) {
    return 'no bin/cache/dart-sdk (run flutter once)';
  }
  final probe = p.join(cache, '.agentctl-probe-$pid');
  final probed = files.write(probe, '').flatMap((_) => files.delete(probe));
  return probed.isLeft() ? 'bin/cache is not writable' : null;
}

/// `…/smriti-mono/frontend` → `…/smriti-mono/frontend-wk-<topic>`.
String worktreePathFor(String mainRoot, String topic) =>
    p.join(p.dirname(mainRoot), '${p.basename(mainRoot)}-wk-$topic');

String featureBranch(String topic) => 'feat-$topic';

String chainBranch(String topic, String chain) => 'feat-$topic--$chain';
