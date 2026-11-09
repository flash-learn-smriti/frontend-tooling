import 'package:fpdart/fpdart.dart';
import 'package:yaml/yaml.dart';

import '../../../core/failure.dart';
import '../../../gates/domain/flutter_tests.dart' show usesFlutter;
import '../../../gates/domain/solve_conflict.dart';
import '../../../plan/domain/entities/dep_entry.dart';
import '../../../plan/domain/entities/step.dart';
import '../../../workspace/domain/host_environment.dart';
import '../../../workspace/domain/retry.dart' show transientText;
import '../../../workspace/domain/shell.dart' show tail;
import '../../../workspace/domain/workspace.dart';

/// Applies a step's `deps:` and `version:` to the worktree; commits nothing.
class DepsApplier {
  DepsApplier(this.ws, {required this.host, this.sdk});

  final Workspace ws;

  /// The SDK whose `bin` goes first on PATH; PATH as is when null.
  final String? sdk;

  /// Where PATH is read from.
  final HostEnvironment host;

  static const _lock = 'pubspec.lock';

  static Set<String> _devNames(String pubspec) {
    final doc = loadYaml(pubspec);
    final section = doc is YamlMap ? doc['dev_dependencies'] : null;
    return section is YamlMap ? {for (final k in section.keys) '$k'} : {};
  }

  /// Runs `pub remove`, then one `pub add` of the `upgrade:` descriptors
  /// (keeping a dev dependency in its section) and the `add:` ones, then
  /// rewrites `version:`, per package. A failing pub call puts the pubspecs
  /// and lock back; a version-solving failure returns the conflict report.
  Future<Either<Failure, Unit>> apply(Step step) async {
    final dirs = <String, String>{};
    for (final pkg in step.packages) {
      final dir = ws.packageDir(pkg);
      if (dir == null) return Left(Failure.gate('no package $pkg'));
      dirs[pkg] = dir;
    }
    final snapshot = <String, String>{
      for (final dir in dirs.values)
        '$dir/pubspec.yaml': ws.read('$dir/pubspec.yaml'),
      if (ws.exists(_lock)) _lock: ws.read(_lock),
    };
    final env = {if (sdk != null) 'PATH': '$sdk/bin:${host['PATH']}'};

    for (final MapEntry(key: pkg, value: dir) in dirs.entries) {
      final deps = step.deps[pkg];
      final tool = usesFlutter(ws, dir) ? 'flutter' : 'dart';
      final dev = _devNames(snapshot['$dir/pubspec.yaml']!);
      final entries = [
        for (final raw in deps?.upgrade ?? const <String>[])
          ?DepEntry.parse(raw),
      ];
      final adds = [
        for (final raw in deps?.add ?? const <String>[]) ?DepEntry.parse(raw),
      ];
      final addArgs = [
        for (final e in entries)
          dev.contains(e.name) ? 'dev:${e.name}:${e.constraint}' : e.descriptor,
        for (final e in adds) e.descriptor,
      ];
      final calls = <(String, List<String>, List<String>)>[
        if (deps != null && deps.remove.isNotEmpty)
          ('remove', deps.remove, deps.remove),
        if (addArgs.isNotEmpty)
          (
            'add',
            addArgs,
            [
              for (final e in [...entries, ...adds]) e.name,
            ],
          ),
      ];
      for (final (verb, args, names) in calls) {
        final r = await ws.runWithEnv(
          tool,
          ['pub', verb, ...args],
          cwd: ws.abs(dir),
          env: env,
        );
        if (r.ok) continue;
        snapshot.forEach(ws.write);
        final conflict = solveConflict(
          ws,
          dir: dir,
          names: names,
          output: r.output,
        );
        if (conflict != null) {
          return Left(
            Failure.gate(
              '$tool pub $verb failed in $dir: $conflict',
              isTransient: false,
            ),
          );
        }
        return Left(
          Failure.gate(
            '$tool pub $verb failed in $dir:\n${tail(r.output, 15)}',
            isTransient: transientText(r.output),
          ),
        );
      }
      final version = step.versions[pkg];
      if (version != null) {
        final file = '$dir/pubspec.yaml';
        ws.write(
          file,
          ws
              .read(file)
              .replaceFirst(
                RegExp(r'^version:.*$', multiLine: true),
                'version: $version',
              ),
        );
      }
    }
    return const Right(unit);
  }
}
