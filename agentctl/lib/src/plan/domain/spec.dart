import 'package:agentctl/src/core/failure_bridge.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/plan/domain/entities/step.dart';
import 'package:agentctl/src/workspace/domain/file_store.dart';
import 'package:path/path.dart' as p;

import '../../workspace/domain/repositories/git_repository_interface.dart'
    show GitRepositoryInterface;
import '../../workspace/domain/workspace.dart';

export 'entities/step.dart';

const tddModes = {'strict', 'behaviour', 'none', 'characterize', 'refactor'};
const runnerModes = {'agent', 'human'};

final _chainDir = RegExp(r'^(\d\d)-[a-z0-9_-]+$');
final _stepFile = RegExp(r'^(\d\d)-(\d\d)-[a-z0-9_-]+\.md$');
final _decisionRow = RegExp(r'^\|\s*\**(D\d+)\**\s*\|', multiLine: true);

class Chain {
  Chain(this.number, this.dir, this.steps);

  final int number;
  final String dir;
  final List<Step> steps;

  String get tag => number.toString().padLeft(2, '0');
  String get name => p.posix.basename(dir);

  /// Every step is run by hand.
  bool get isHuman => steps.isNotEmpty && steps.every((s) => s.isHuman);
}

/// Where every feature spec lives, inside the `docs/` Obsidian vault.
const specsRoot = 'docs/specs';

/// A boolean from a document's leading frontmatter: exactly `key: true` or
/// `key: false`; null for an absent key, a quote, a comment or any other word.
bool? frontmatterFlag(String doc, String key) {
  final front = RegExp(r'^---\r?\n.*?\r?\n---', dotAll: true).firstMatch(doc);
  if (front == null) return null;
  final m = RegExp(
    '^${RegExp.escape(key)}:[ \\t]*(true|false)[ \\t]*\\r?\$',
    multiLine: true,
  ).firstMatch(front[0]!);
  return m == null ? null : m[1] == 'true';
}

/// A number from a document's leading frontmatter: `key: 90` or `key: 88.7`;
/// null for an absent key, a quote, a bare dot (`1.`, `.5`) or any word.
double? frontmatterNumber(String doc, String key) {
  final front = RegExp(r'^---\r?\n.*?\r?\n---', dotAll: true).firstMatch(doc);
  if (front == null) return null;
  final m = RegExp(
    '^${RegExp.escape(key)}:[ \\t]*(\\d+(\\.\\d+)?)[ \\t]*\\r?\$',
    multiLine: true,
  ).firstMatch(front[0]!);
  return m == null ? null : double.parse(m[1]!);
}

/// `coverage_floor` of `docs/specs/<topic>/requirements.md`; null when the
/// file or the key is absent.
double? coverageFloorOf(Workspace ws, String topic) {
  final path = '${Plan.dirOf(topic)}/requirements.md';
  return ws.exists(path)
      ? frontmatterNumber(ws.read(path), 'coverage_floor')
      : null;
}

/// [frontmatterFlag] `self_hosting` of the requirements committed at `HEAD`;
/// false when the file is missing there.
Future<bool> selfHostingAtHead(GitRepositoryInterface git, String topic) async {
  final doc = (await git.showFile(
    'HEAD',
    '${Plan.dirOf(topic)}/requirements.md',
  )).toNullable();
  return doc != null && (frontmatterFlag(doc, 'self_hosting') ?? false);
}

/// `docs/specs/<topic>/`: requirements, plan and every chain's steps.
class Plan {
  Plan(
    this.topic,
    this.dir,
    this.chains,
    this.decisions,
    this.issues, {
    this.format = 1,
    this.selfHosting = false,
  });

  static String dirOf(String topic) => '$specsRoot/$topic';

  static Plan load(Workspace ws, String topic) {
    final dir = dirOf(topic);
    if (!ws.exists(dir)) throw GateError('no such spec: $dir');
    final issues = <String>[];
    final decisions = <String>{};
    var format = 1;
    var selfHosting = false;
    if (ws.exists('$dir/requirements.md')) {
      selfHosting =
          frontmatterFlag(ws.read('$dir/requirements.md'), 'self_hosting') ??
          false;
    } else {
      issues.add('$dir/requirements.md is missing');
    }
    if (ws.exists('$dir/plan.md')) {
      final doc = ws.read('$dir/plan.md');
      decisions.addAll(_decisionRow.allMatches(doc).map((m) => m[1]!));
      final front = RegExp(
        r'^---\r?\n(.*?)\r?\n---',
        dotAll: true,
      ).firstMatch(doc);
      final declared = RegExp(
        r'^format:\s*(\d+)\s*$',
        multiLine: true,
      ).firstMatch(front?[1] ?? '');
      if (declared != null) format = int.parse(declared[1]!);
    } else {
      issues.add('$dir/plan.md is missing');
    }

    final chains = <Chain>[];
    final chainsDir = '$dir/chains';
    if (!ws.exists(chainsDir)) {
      issues.add('$dir/chains/ is missing');
    } else {
      final dirs = ws.files
          .list(ws.abs(chainsDir))
          .orThrow()
          .where((e) => e.type == EntryType.directory);
      for (final d in dirs) {
        final name = p.basename(d.path);
        final m = _chainDir.firstMatch(name);
        if (m == null) {
          issues.add('chain dir "$name" is not NN-slug');
          continue;
        }
        final files = ws.files
            .list(d.path)
            .orThrow()
            .where((e) => e.type == EntryType.file);
        final steps = <Step>[];
        for (final f in files) {
          final base = p.basename(f.path);
          if (!base.endsWith('.md')) continue;
          final rel = '$dir/chains/$name/$base';
          if (_stepFile.firstMatch(base) == null) {
            issues.add('$rel: step file is not CC-SS-slug.md');
            continue;
          }
          steps.add(Step.parse(rel, ws.files.read(f.path).orThrow()));
        }
        chains.add(Chain(int.parse(m[1]!), '$dir/chains/$name', steps));
      }
    }
    return Plan(
      topic,
      dir,
      chains,
      decisions,
      issues,
      format: format,
      selfHosting: selfHosting,
    );
  }

  final String topic;

  /// `format:` in plan.md's frontmatter; plans without one are format 1,
  /// which `plan-check` rejects as retired.
  final int format;
  final String dir;
  final List<Chain> chains;
  final Set<String> decisions;

  /// `self_hosting: true` in requirements.md's frontmatter: the feature's
  /// chains may change `tool/agentctl` and run it from the trusted root.
  final bool selfHosting;

  /// Plan-level problems found while loading.
  final List<String> issues;

  String get requirements => '$dir/requirements.md';

  Chain chain(int number) => chains.firstWhere(
    (c) => c.number == number,
    orElse: () => throw GateError('$topic has no chain $number'),
  );

  Step step(String id) {
    for (final c in chains) {
      for (final s in c.steps) {
        if (s.id == id) return s;
      }
    }
    throw GateError('$topic has no step $id');
  }
}
