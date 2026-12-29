import 'dart:convert';

import 'package:agentctl/src/core/failure_bridge.dart';
import 'package:agentctl/src/plan/domain/spec.dart';
import 'package:agentctl/src/workspace/domain/clock.dart';
import 'package:agentctl/src/workspace/domain/file_store.dart';
import 'package:agentctl/src/workspace/domain/repo.dart';
import 'package:agentctl/src/workspace/domain/repositories/git_repository_interface.dart';
import 'package:agentctl/src/workspace/domain/shell.dart';
import 'package:agentctl/src/workspace/domain/state_file.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:path/path.dart' as p;

part 'halt_memory.freezed.dart';

@Freezed(fromJson: false, toJson: false)
abstract class HaltRecord with _$HaltRecord {
  const factory HaltRecord({
    required String key,

    required String where,
    required String reason,
    required String head,
    required String tree,
    required String plan,
    required String report,

    required bool exhausted,

    @Default(false) bool overridable,
  }) = _HaltRecord;
  const HaltRecord._();

  factory HaltRecord.fromJson(Map<String, Object?> j) => HaltRecord(
    key: j['key']! as String,
    where: j['where']! as String,
    reason: j['reason']! as String,
    head: j['head']! as String,
    tree: j['tree']! as String,
    plan: j['plan']! as String,
    report: j['report']! as String,
    exhausted: j['exhausted'] == true,
    overridable: j['overridable'] == true,
  );

  Map<String, Object?> toJson() => <String, Object?>{
    'key': key,
    'where': where,
    'reason': reason,
    'head': head,
    'tree': tree,
    'plan': plan,
    'report': report,
    'exhausted': exhausted,
    'overridable': overridable,
  };

  void save(String path, {required FileStore files}) =>
      writeAtomic(path, jsonEncode(toJson()), files: files);

  static HaltRecord? load(
    String path, {
    required FileStore files,
    required Clock clock,
    void Function(String)? log,
  }) =>
      readJson(path, HaltRecord.fromJson, log: log, files: files, clock: clock);

  bool matches(HaltState now) =>
      head == now.head && tree == now.tree && plan == now.plan;
}

class HaltState {
  const HaltState({required this.head, required this.tree, required this.plan});

  final String head;
  final String tree;
  final String plan;

  static Future<HaltState> read(
    Workspace ws,
    Repo repo,
    Chain chain,
    String key,
  ) async => HaltState(
    head: await repo.gitRepository.head().orThrow(),
    tree: await _treeHash(ws, repo.gitRepository),
    plan: _planHash(ws, chain, key),
  );
}

/// ponytail: Hashes the uncommitted content, since `git status` alone misses a
/// second edit to a file that is already modified.
Future<String> _treeHash(Workspace ws, GitRepositoryInterface git) async {
  final ProcResult status = await git.run(<String>[
    'status',
    '--porcelain=v1',
    '-z',
    '-uall',
  ]).orThrow();
  final ProcResult diff = await git.run(<String>[
    'diff',
    'HEAD',
    '--binary',
  ]).orThrow();
  final ProcResult untracked = await git.run(<String>[
    'ls-files',
    '--others',
    '--exclude-standard',
    '-z',
  ]).orThrow();
  return sha256Of(<List<int>>[
    utf8.encode(status.stdout),
    utf8.encode(diff.stdout),
    for (final String path in untracked.stdout.split('\x00'))
      if (path.isNotEmpty) ...<List<int>>[
        utf8.encode(path),
        if (ws.files.type(ws.abs(path)) == EntryType.file)
          ws.files.readBytes(ws.abs(path)).orThrow(),
      ],
  ]);
}

String _planHash(Workspace ws, Chain chain, String key) {
  final Step? step = _stepOf(chain, key);
  if (step != null && ws.exists(step.path)) {
    return sha256OfText(ws.read(step.path));
  }
  return _chainHash(ws, ws.abs(chain.dir));
}

Step? _stepOf(Chain chain, String key) {
  final String? id = RegExp(r'^(\d+-\d+)/').firstMatch(key)?[1];
  return chain.steps.where((Step s) => s.id == id).firstOrNull;
}

String _chainHash(Workspace ws, String dir) {
  final List<String> paths = _chainFilePaths(ws, dir);
  return _chainDigest(dir, paths, <List<int>>[
    for (final String f in paths) ws.files.readBytes(f).orThrow(),
  ]);
}

List<String> _chainFilePaths(Workspace ws, String dir) =>
    (ws.files.exists(dir)
          ? <String>[
              for (final FileEntry e
                  in ws.files.list(dir, recursive: true).orThrow())
                if (e.type == EntryType.file) e.path,
            ]
          : <String>[])
      ..sort();

String _chainDigest(String dir, List<String> paths, List<List<int>> contents) =>
    sha256Of(<List<int>>[
      for (int i = 0; i < paths.length; i++) ...<List<int>>[
        utf8.encode(p.relative(paths[i], from: dir)),
        contents[i],
      ],
    ]);
