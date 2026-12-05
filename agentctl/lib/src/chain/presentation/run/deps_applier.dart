import 'package:agentctl/src/core/failure.dart';
import 'package:agentctl/src/gates/domain/flutter_tests.dart' show usesFlutter;
import 'package:agentctl/src/gates/domain/solve_conflict.dart';
import 'package:agentctl/src/plan/domain/entities/dep_entry.dart';
import 'package:agentctl/src/plan/domain/entities/package_deps.dart';
import 'package:agentctl/src/plan/domain/entities/step.dart';
import 'package:agentctl/src/workspace/domain/host_environment.dart';
import 'package:agentctl/src/workspace/domain/retry.dart' show transientText;
import 'package:agentctl/src/workspace/domain/shell.dart' show ProcResult, tail;
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:fpdart/fpdart.dart';
import 'package:yaml/yaml.dart';

class DepsApplier {
  DepsApplier(this.ws, {required this.host, this.sdk});

  final Workspace ws;

  final String? sdk;

  final HostEnvironment host;

  static const String _lock = 'pubspec.lock';

  static Set<String> _devNames(String pubspec) {
    final dynamic doc = loadYaml(pubspec);
    final dynamic section = doc is YamlMap ? doc['dev_dependencies'] : null;
    return section is YamlMap
        ? <String>{for (final dynamic k in section.keys) '$k'}
        : <String>{};
  }

  Future<Either<Failure, Unit>> apply(Step step) async {
    final Map<String, String> dirs = <String, String>{};
    for (final String pkg in step.packages) {
      final String? dir = ws.packageDir(pkg);
      if (dir == null) {
        return Left<Failure, Unit>(Failure.gate('no package $pkg'));
      }
      dirs[pkg] = dir;
    }
    final Map<String, String> snapshot = <String, String>{
      for (final String dir in dirs.values)
        '$dir/pubspec.yaml': ws.read('$dir/pubspec.yaml'),
      if (ws.exists(_lock)) _lock: ws.read(_lock),
    };
    final Map<String, String> env = <String, String>{
      if (sdk != null) 'PATH': '$sdk/bin:${host['PATH']}',
    };

    for (final MapEntry<String, String>(key: String pkg, value: String dir)
        in dirs.entries) {
      final PackageDeps? deps = step.deps[pkg];
      final String tool = usesFlutter(ws, dir) ? 'flutter' : 'dart';
      final Set<String> dev = _devNames(snapshot['$dir/pubspec.yaml']!);
      final List<DepEntry> entries = <DepEntry>[
        for (final String raw in deps?.upgrade ?? const <String>[])
          ?DepEntry.parse(raw),
      ];
      final List<DepEntry> adds = <DepEntry>[
        for (final String raw in deps?.add ?? const <String>[])
          ?DepEntry.parse(raw),
      ];
      final List<String> addArgs = <String>[
        for (final DepEntry e in entries)
          if (dev.contains(e.name))
            'dev:${e.name}:${e.constraint}'
          else
            e.descriptor,
        for (final DepEntry e in adds) e.descriptor,
      ];
      final List<(String, List<String>, List<String>)> calls =
          <(String, List<String>, List<String>)>[
            if (deps != null && deps.remove.isNotEmpty)
              ('remove', deps.remove, deps.remove),
            if (addArgs.isNotEmpty)
              (
                'add',
                addArgs,
                <String>[
                  for (final DepEntry e in <DepEntry>[...entries, ...adds])
                    e.name,
                ],
              ),
          ];
      for (final (String verb, List<String> args, List<String> names)
          in calls) {
        final ProcResult r = await ws.runWithEnv(
          tool,
          <String>['pub', verb, ...args],
          cwd: ws.abs(dir),
          env: env,
        );
        if (r.ok) {
          continue;
        }
        snapshot.forEach(ws.write);
        final String? conflict = solveConflict(
          ws,
          dir: dir,
          names: names,
          output: r.output,
        );
        if (conflict != null) {
          return Left<Failure, Unit>(
            Failure.gate('$tool pub $verb failed in $dir: $conflict'),
          );
        }
        return Left<Failure, Unit>(
          Failure.gate(
            '$tool pub $verb failed in $dir:\n${tail(r.output, 15)}',
            isTransient: transientText(r.output),
          ),
        );
      }
      final String? version = step.versions[pkg];
      if (version != null) {
        final String file = '$dir/pubspec.yaml';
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
    return const Right<Failure, Unit>(unit);
  }
}
