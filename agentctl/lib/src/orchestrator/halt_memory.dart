import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

import '../core/failure_bridge.dart';
import '../spec.dart';
import '../workspace.dart';
import '../workspace/domain/repositories/git_repository_interface.dart';
import 'repo.dart';
import 'state_file.dart';

/// What a halt was about and what the tree looked like when it was reported,
/// kept in [StatePaths.halt]. A re-run that finds the same head, tree and plan
/// would only halt again, so it stops before spending anything.
class HaltRecord {
  HaltRecord({
    required this.key,
    required this.where,
    required this.reason,
    required this.head,
    required this.tree,
    required this.plan,
    required this.report,
    required this.exhausted,
    this.overridable = false,
  });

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

  /// The unit of work last started.
  final String key;

  /// What the halt named: the ladder's unit for a spent ladder.
  final String where;
  final String reason;
  final String head;
  final String tree;
  final String plan;
  final String report;

  /// The halted unit climbed its whole ladder on this tree.
  final bool exhausted;

  /// A gate's verdict caused the halt, so a human may replace it
  /// ([GateOverride]).
  final bool overridable;

  Map<String, Object?> toJson() => {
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

  void save(String path) => writeAtomic(path, jsonEncode(toJson()));

  static HaltRecord? load(String path, {void Function(String)? log}) =>
      readJson(path, HaltRecord.fromJson, log: log);

  /// Whether the repository is exactly as this halt left it.
  bool matches(HaltState now) =>
      head == now.head && tree == now.tree && plan == now.plan;
}

/// The three hashes a halt is pinned to.
class HaltState {
  const HaltState({required this.head, required this.tree, required this.plan});

  final String head;
  final String tree;
  final String plan;

  /// Reads them for the unit [key] of [chain]: the step file for a step's
  /// unit, the chain's whole directory for a chain-level one.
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

/// The uncommitted state, by content: `git status` alone would miss a second
/// edit to a file that was already modified.
Future<String> _treeHash(Workspace ws, GitRepositoryInterface git) async {
  final status = await git.run([
    'status',
    '--porcelain=v1',
    '-z',
    '-uall',
  ]).orThrow();
  final diff = await git.run(['diff', 'HEAD', '--binary']).orThrow();
  final untracked = await git.run([
    'ls-files',
    '--others',
    '--exclude-standard',
    '-z',
  ]).orThrow();
  return sha256Of([
    utf8.encode(status.stdout),
    utf8.encode(diff.stdout),
    for (final path in untracked.stdout.split('\x00'))
      if (path.isNotEmpty) ...[
        utf8.encode(path),
        if (File(ws.abs(path)).existsSync())
          File(ws.abs(path)).readAsBytesSync(),
      ],
  ]);
}

String _planHash(Workspace ws, Chain chain, String key) {
  final id = RegExp(r'^(\d+-\d+)/').firstMatch(key)?[1];
  final step = chain.steps.where((s) => s.id == id).firstOrNull;
  if (step != null && ws.exists(step.path)) {
    return sha256OfText(ws.read(step.path));
  }
  final dir = Directory(ws.abs(chain.dir));
  final files = dir.existsSync()
      ? [
          for (final e in dir.listSync(recursive: true))
            if (e is File) e.path,
        ]
      : <String>[];
  files.sort();
  return sha256Of([
    for (final f in files) ...[
      utf8.encode(p.relative(f, from: dir.path)),
      File(f).readAsBytesSync(),
    ],
  ]);
}
