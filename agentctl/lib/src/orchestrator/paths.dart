import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

import '../result.dart';
import '../shell.dart';

/// Where the orchestrator keeps what agents must not touch: the ledger, the
/// in-progress record, per-launch settings and briefs, and the compiled gate
/// binary. It lives outside the worktree, so the sandbox hides it from agents.
class StatePaths {
  StatePaths(this.dir);

  factory StatePaths.forTopic(String topic) {
    final base =
        Platform.environment['XDG_STATE_HOME'] ??
        p.join(_home(), '.local', 'state');
    return StatePaths(p.join(base, 'agentctl', topic));
  }

  /// Machine-wide file of finished chains' token totals, for the budget.
  static String history() {
    final base =
        Platform.environment['XDG_STATE_HOME'] ??
        p.join(_home(), '.local', 'state');
    return p.join(base, 'agentctl', 'chain-totals.jsonl');
  }

  final String dir;

  String ledger(String chain) => p.join(dir, 'chain-$chain.jsonl');
  String get inProgress => p.join(dir, 'current.json');
  String get binDir => p.join(dir, 'bin');
  String get agentctlBin => p.join(binDir, 'agentctl');
  String settings(String role) => p.join(dir, 'settings', '$role.json');
  String brief(String session) => p.join(dir, 'briefs', '$session.md');
  String log(String session) => p.join(dir, 'logs', '$session.jsonl');
  String get stopDir => p.join(dir, 'stop');
  String review(String chain, String stage) =>
      p.join(dir, 'review', 'chain-$chain-$stage.json');
  String get disputes => p.join(dir, 'disputes.json');
  String bench(String chain) => p.join(dir, 'bench', 'chain-$chain.json');

  void ensure() {
    for (final d in ['settings', 'briefs', 'logs', 'stop', 'review', 'bin']) {
      Directory(p.join(dir, d)).createSync(recursive: true);
    }
  }
}

String _home() =>
    Platform.environment['HOME'] ?? (throw GateError('HOME is not set'));

/// The Flutter SDK root with symlinks resolved. The sandbox doesn't follow
/// mise's `latest` symlink, so agents and gates get the real path on PATH.
/// Asked of `flutter` itself: the first `flutter` on PATH may be a shim or a
/// wrapper (mise, snap, the AUR package) living outside the SDK.
Future<String> resolveFlutterSdk(Shell shell) async {
  final override = Platform.environment['AGENT_FLUTTER_SDK'];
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
  final resolved = Directory(root).resolveSymbolicLinksSync();
  final problem = flutterSdkProblem(resolved);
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
String? flutterSdkProblem(String root) {
  if (!File(p.join(root, 'bin', 'flutter')).existsSync()) {
    return 'no bin/flutter';
  }
  final cache = p.join(root, 'bin', 'cache');
  if (!Directory(p.join(cache, 'dart-sdk')).existsSync()) {
    return 'no bin/cache/dart-sdk (run flutter once)';
  }
  final probe = File(p.join(cache, '.agentctl-probe-$pid'));
  try {
    probe.writeAsStringSync('');
    probe.deleteSync();
  } on FileSystemException {
    return 'bin/cache is not writable';
  }
  return null;
}

/// `…/smriti-mono/frontend` → `…/smriti-mono/frontend-wk-<topic>`.
String worktreePathFor(String mainRoot, String topic) =>
    p.join(p.dirname(mainRoot), '${p.basename(mainRoot)}-wk-$topic');

String featureBranch(String topic) => 'feat-$topic';

String chainBranch(String topic, String chain) => 'feat-$topic--$chain';
