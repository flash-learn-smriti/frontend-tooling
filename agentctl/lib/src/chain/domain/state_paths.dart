import 'dart:convert';
import 'dart:io' show Platform, pid;

import 'package:agentctl/src/core/failure.dart';
import 'package:agentctl/src/core/failure_bridge.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/workspace/domain/file_store.dart';
import 'package:agentctl/src/workspace/domain/host_environment.dart';
import 'package:agentctl/src/workspace/domain/host_profile.dart';
import 'package:agentctl/src/workspace/domain/shell.dart';
import 'package:agentctl/src/workspace/domain/state_file.dart';
import 'package:fpdart/fpdart.dart';
import 'package:path/path.dart' as p;

class StatePaths {
  StatePaths(this.dir, {required this.files});

  factory StatePaths.forTopic(
    String topic, {
    required HostEnvironment host,
    required FileStore files,
  }) => StatePaths(p.join(_base(host), 'agentctl', topic), files: files);

  static String _base(HostEnvironment host) => stateBase(host.all);

  static String stateBase(Map<String, String> env, {bool? windows}) {
    final String? xdg = env['XDG_STATE_HOME'];
    if (xdg != null) {
      return xdg;
    }
    if (windows ?? Platform.isWindows) {
      return env['LOCALAPPDATA'] ??
          (throw GateError('LOCALAPPDATA is not set'));
    }
    return p.join(_home(env), '.local', 'state');
  }

  static String history({required HostEnvironment host}) =>
      p.join(_base(host), 'agentctl', 'chain-totals.jsonl');

  static String sdkManifest(String version, {required HostEnvironment host}) =>
      p.join(_base(host), 'agentctl', 'sdk-manifest-$version.json');

  static String machineLock({required HostEnvironment host}) =>
      p.join(_base(host), 'agentctl', 'machine.lock');

  final String dir;
  final FileStore files;

  String ledger(String chain) => p.posix.join(dir, 'chain-$chain.jsonl');

  String runNote(String chain) => p.posix.join(dir, 'runs', 'chain-$chain.md');
  String get inProgress => p.posix.join(dir, 'current.json');
  String get runLock => p.posix.join(dir, 'run.lock');

  String halt(String chain) => p.posix.join(dir, 'halt-$chain.json');

  String get needsSync => p.posix.join(dir, 'needs-sync');

  String get status => p.posix.join(dir, 'status.json');
  String get binDir => p.posix.join(dir, 'bin');

  String get gateCacheDir => p.posix.join(dir, 'gate-cache');
  String get agentctlBin => p.posix.join(binDir, _exe);

  String get toolingDir => p.posix.join(dir, 'tooling');
  String get runSh => p.posix.join(toolingDir, 'run.sh');

  String get trustedDir => p.posix.join(dir, 'trusted');
  String get trustedBin => p.posix.join(dir, 'trusted-bin', _exe);

  static String get _exe => Platform.isWindows ? 'agentctl.exe' : 'agentctl';

  String settings(String role) => p.posix.join(dir, 'settings', '$role.json');
  String brief(String session) => p.posix.join(dir, 'briefs', '$session.md');

  String inlined(String session) =>
      p.posix.join(dir, 'briefs', '$session.inlined');

  void writeBrief(String session, String text, List<String> inlined) {
    writeAtomic(brief(session), text, files: files);
    writeAtomic(
      this.inlined(session),
      <String>[for (final String f in inlined) '$f\n'].join(),
      files: files,
    );
  }

  String log(String session) => p.posix.join(dir, 'logs', '$session.jsonl');
  String get stopDir => p.posix.join(dir, 'stop');
  String review(String chain, String stage) =>
      p.posix.join(dir, 'review', 'chain-$chain-$stage.json');
  String get disputes => p.posix.join(dir, 'disputes.json');

  String allowRemoved(String chain, String finding) =>
      p.posix.join(binDir, 'allow-removed-$chain-$finding.json');
  String bench(String chain) => p.posix.join(dir, 'bench', 'chain-$chain.json');

  void ensure() {
    for (final String d in <String>[
      'settings',
      'briefs',
      'logs',
      'stop',
      'review',
      'bin',
      'gate-cache',
      'tooling',
    ]) {
      files.createDir(p.posix.join(dir, d)).orThrow();
    }
  }
}

String _home(Map<String, String> env) =>
    env['HOME'] ?? (throw GateError('HOME is not set'));

Future<String> resolveHostSdk(
  Shell shell, {
  required HostEnvironment host,
  required FileStore files,
}) async {
  if (HostProfile.current.usesFlutter) {
    return resolveFlutterSdk(shell, host: host, files: files);
  }
  final String? override = host['AGENT_DART_SDK'];
  final String root;
  if (override != null && override.isNotEmpty) {
    root = override;
  } else {
    final ProcResult r = Platform.isWindows
        ? await shell.run('where.exe', <String>['dart'])
        : await shell.run('zsh', <String>[
            '-c',
            r'dirname "$(dirname "$(readlink -f "$(command -v dart)")")"',
          ]);
    final String found = Platform.isWindows
        ? p.posix.dirname(
            p.posix.dirname(r.stdout.trim().split(RegExp(r'\r?\n')).first),
          )
        : r.stdout.trim();
    root = r.ok && r.stdout.trim().isNotEmpty
        ? found
        : throw GateError(
            'could not locate the Dart SDK (is dart on PATH?):\n'
            '${tail(r.output, 10)}',
          );
  }
  final String resolved = files.resolveLinks(root).orThrow();
  final String dartBin = Platform.isWindows ? 'dart.exe' : 'dart';
  if (!files.exists(p.posix.join(resolved, 'bin', dartBin))) {
    throw GateError(
      'Dart SDK $resolved: no bin/dart; point AGENT_DART_SDK at one.',
    );
  }
  return resolved;
}

/// ponytail: The sandbox does not follow mise's `latest` symlink, so the SDK
/// root is resolved to its real path before it goes on PATH.
Future<String> resolveFlutterSdk(
  Shell shell, {
  required HostEnvironment host,
  required FileStore files,
}) async {
  final String? override = host['AGENT_FLUTTER_SDK'];
  final String root;
  if (override != null && override.isNotEmpty) {
    root = override;
  } else {
    final ProcResult r = await shell.run('flutter', <String>[
      '--version',
      '--machine',
    ]);
    root =
        (r.ok ? flutterRootFrom(r.stdout) : null) ??
        (throw GateError(
          'could not ask flutter for its SDK root (is it on PATH?):\n'
          '${tail(r.output, 10)}',
        ));
  }
  final String resolved = files.resolveLinks(root).orThrow();
  final String? problem = flutterSdkProblem(resolved, files: files);
  if (problem != null) {
    throw GateError(
      'Flutter SDK $resolved: $problem. The sandboxes need a plain, '
      'writable SDK (a mise or git install); point AGENT_FLUTTER_SDK at one.',
    );
  }
  return resolved;
}

/// ponytail: Parses `flutterRoot` from `flutter --version --machine` output
/// that may print a banner before the JSON.
String? flutterRootFrom(String output) {
  final int start = output.indexOf('{');
  if (start < 0) {
    return null;
  }
  try {
    final Object? json = jsonDecode(output.substring(start));
    return json is Map ? json['flutterRoot'] as String? : null;
  } on FormatException {
    return null;
  }
}

/// ponytail: Flutter writes its own `bin/cache` on every call, so an SDK root
/// that is read-only cannot serve the sandboxes.
String? flutterSdkProblem(String root, {required FileStore files}) {
  if (!files.exists(
    p.posix.join(root, 'bin', Platform.isWindows ? 'flutter.bat' : 'flutter'),
  )) {
    return 'no bin/flutter';
  }
  final String cache = p.posix.join(root, 'bin', 'cache');
  if (!files.exists(p.posix.join(cache, 'dart-sdk'))) {
    return 'no bin/cache/dart-sdk (run flutter once)';
  }
  final String probe = p.posix.join(cache, '.agentctl-probe-$pid');
  final Either<Failure, Unit> probed = files
      .write(probe, '')
      .flatMap((_) => files.delete(probe));
  return probed.isLeft() ? 'bin/cache is not writable' : null;
}

String worktreePathFor(String mainRoot, String topic) =>
    p.join(p.dirname(mainRoot), '${p.basename(mainRoot)}-wk-$topic');

String featureBranch(String topic) =>
    '${HostProfile.current.branchPrefix}$topic';

String chainBranch(String topic, String chain) =>
    '${featureBranch(topic)}--$chain';
