import 'package:agentctl/src/core/failure_bridge.dart';
import 'package:agentctl/src/workspace/data/io_file_store.dart';
import 'package:agentctl/src/workspace/domain/file_store.dart';
import 'package:path/path.dart' as p;
import 'package:yaml/yaml.dart';

import 'result.dart';
import 'shell.dart';

/// The frontend repository: its root, git, and package directories.
class Workspace {
  Workspace(
    this.root,
    this.shell, {
    this.gitDir,
    this.files = const IoFileStore(),
  });

  final String root;
  final Shell shell;

  /// The filesystem every [exists], [read] and [write] goes through.
  final FileStore files;

  /// The git dir every [git] call is pinned to, resolved once by the
  /// orchestrator; null leaves git to find it through `.git`.
  final String? gitDir;

  static Future<Workspace> discover(Shell shell) async {
    final r = await shell.run('git', ['rev-parse', '--show-toplevel']);
    if (!r.ok) throw GateError('not inside a git repository');
    return Workspace(r.stdout.trim(), shell);
  }

  String abs(String rel) => p.normalize(p.join(root, rel));

  bool exists(String rel) => files.exists(abs(rel));

  String read(String rel) => files.read(abs(rel)).orThrow();

  void write(String rel, String content) =>
      files.write(abs(rel), content).orThrow();

  /// `feature_deck` → `packages/feature_deck`; `smriti` or `apps/smriti` →
  /// `apps/smriti`. Null when no such package exists.
  String? packageDir(String name) {
    for (final candidate in [name, 'packages/$name', 'apps/$name']) {
      if (exists(p.posix.join(candidate, 'pubspec.yaml'))) return candidate;
    }
    return null;
  }

  /// The workspace members the root `pubspec.yaml` lists under `workspace:`,
  /// as directories, in the order it lists them.
  List<String> members() {
    if (!exists('pubspec.yaml')) return const [];
    final YamlNode yaml;
    try {
      yaml = loadYamlNode(read('pubspec.yaml'));
    } on YamlException {
      return const [];
    }
    final list = yaml is YamlMap ? yaml['workspace'] : null;
    return list is YamlList ? [for (final m in list) '$m'] : const [];
  }

  /// The package directory owning [path], e.g. `packages/core/lib/x.dart` →
  /// `packages/core`.
  static String? owningPackage(String path) {
    final parts = p.posix.split(path);
    if (parts.length < 3) return null;
    if (parts[0] == 'packages' || parts[0] == 'apps') {
      return p.posix.join(parts[0], parts[1]);
    }
    if (parts[0] == 'tool' && parts[1] == 'agentctl') return 'tool/agentctl';
    return null;
  }

  Future<ProcResult> run(String exe, List<String> args, {String? cwd}) =>
      shell.run(exe, args, cwd: cwd == null ? root : abs(cwd));

  /// Runs git with hooks and fsmonitor off, so no repository config or
  /// hook can make the caller run a program, and pinned to [gitDir] when set.
  Future<ProcResult> git(List<String> args, {String? cwd}) => run('git', [
    if (gitDir != null) ...['--git-dir=$gitDir', '--work-tree=$root'],
    '-c',
    'core.fsmonitor=false',
    '-c',
    'core.hooksPath=/dev/null',
    ...args,
  ], cwd: cwd);

  /// [run] with [env] added to (or overriding) the inherited environment.
  Future<ProcResult> runWithEnv(
    String exe,
    List<String> args, {
    required Map<String, String> env,
    String? cwd,
    Duration? timeout,
  }) => shell.runWithEnv(
    exe,
    args,
    cwd: cwd == null ? root : abs(cwd),
    env: env,
    timeout: timeout,
  );

  /// Runs [command] through bash from [cwd] (default: the root).
  Future<ProcResult> bash(String command, {String? cwd}) =>
      run('bash', ['-c', command], cwd: cwd);
}
