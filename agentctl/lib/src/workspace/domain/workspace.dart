import 'package:agentctl/src/core/failure_bridge.dart';
import 'package:agentctl/src/workspace/domain/file_store.dart';
import 'package:agentctl/src/workspace/domain/host_profile.dart';
import 'package:agentctl/src/workspace/domain/shell.dart';
import 'package:agentctl/src/workspace/domain/virtual_display.dart';
import 'package:path/path.dart' as p;
import 'package:ws_runner/ws_runner.dart' show HostLayout;
import 'package:yaml/yaml.dart';

// quality-ignore: parameter-count — Workspace.runWithEnv mirrors Shell.runWithEnv, which callers and fakes pass by name.

class Workspace {
  Workspace(
    this.root,
    this.shell, {
    required this.files,
    this.gitDir,
    this.devices = DeviceRuns.none,
  });

  final DeviceRuns devices;

  final String root;
  final Shell shell;

  final FileStore files;

  final String? gitDir;

  String abs(String rel) => p.posix.normalize(p.posix.join(root, rel));

  bool exists(String rel) => files.exists(abs(rel));

  String read(String rel) => files.read(abs(rel)).orThrow();

  void write(String rel, String content) =>
      files.write(abs(rel), content).orThrow();

  String? packageDir(String name) {
    for (final String candidate in <String>[
      name,
      for (final String root in HostLayout.codeRoots) '$root$name',
    ]) {
      if (exists(p.posix.join(candidate, 'pubspec.yaml'))) {
        return candidate;
      }
    }
    return null;
  }

  List<String> members() {
    if (!exists('pubspec.yaml')) {
      return const <String>[];
    }
    final YamlNode yaml;
    try {
      yaml = loadYamlNode(read('pubspec.yaml'));
    } on YamlException {
      return const <String>[];
    }
    final Object? list = yaml is YamlMap ? yaml['workspace'] : null;
    return list is YamlList
        ? <String>[for (final Object? m in list) '$m']
        : const <String>[];
  }

  static String? owningPackage(String path) {
    for (final String root in HostLayout.codeRoots) {
      if (path.startsWith(root)) {
        final String rest = path.substring(root.length);
        final int slash = rest.indexOf('/');
        return slash > 0 ? '$root${rest.substring(0, slash)}' : null;
      }
    }
    final String own = HostProfile.current.agentctlDir;
    if (!p.isAbsolute(own) && path.startsWith('$own/')) {
      return own;
    }
    return null;
  }

  Future<ProcResult> run(String exe, List<String> args, {String? cwd}) =>
      shell.run(exe, args, cwd: cwd == null ? root : abs(cwd));

  Future<ProcResult> git(List<String> args, {String? cwd}) => run(
    'git',
    <String>[
      if (gitDir != null) ...<String>['--git-dir=$gitDir', '--work-tree=$root'],
      '-c',
      'core.fsmonitor=false',
      '-c',
      'core.hooksPath=/dev/null',
      ...args,
    ],
    cwd: cwd,
  );

  Future<ProcResult> runWithEnv(
    String exe,
    List<String> args, {
    required Map<String, String> env,
    String? cwd,
    Duration? timeout,
    Settle? settle,
  }) => shell.runWithEnv(
    exe,
    args,
    cwd: cwd == null ? root : abs(cwd),
    env: env,
    timeout: timeout,
    settle: settle,
  );
}
