import 'package:agentctl/src/core/failure_bridge.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/plan/domain/entities/step.dart';
import 'package:agentctl/src/workspace/domain/file_store.dart';
import 'package:agentctl/src/workspace/domain/host_profile.dart';
import 'package:agentctl/src/workspace/domain/repositories/git_repository_interface.dart'
    show GitRepositoryInterface;
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:path/path.dart' as p;

export 'entities/step.dart';

const Set<String> tddModes = <String>{
  'strict',
  'behaviour',
  'none',
  'characterize',
  'refactor',
};
const Set<String> runnerModes = <String>{'agent', 'human'};

final RegExp _chainDir = RegExp(r'^(\d\d)-[a-z0-9_-]+$');
final RegExp _stepFile = RegExp(r'^(\d\d)-(\d\d)-[a-z0-9_-]+\.md$');
final RegExp _decisionRow = RegExp(r'^\|\s*\**(D\d+)\**\s*\|', multiLine: true);

class Chain {
  Chain(this.number, this.dir, this.steps);

  final int number;
  final String dir;
  final List<Step> steps;

  String get tag => number.toString().padLeft(2, '0');
  String get name => p.posix.basename(dir);

  bool get isHuman => steps.isNotEmpty && steps.every((Step s) => s.isHuman);
}

String get specsRoot => HostProfile.current.specsDir;

bool? frontmatterFlag(String doc, String key) {
  final RegExpMatch? front = RegExp(
    r'^---\r?\n.*?\r?\n---',
    dotAll: true,
  ).firstMatch(doc);
  if (front == null) {
    return null;
  }
  final RegExpMatch? m = RegExp(
    '^${RegExp.escape(key)}:[ \\t]*(true|false)[ \\t]*\\r?\$',
    multiLine: true,
  ).firstMatch(front[0]!);
  return m == null ? null : m[1] == 'true';
}

double? frontmatterNumber(String doc, String key) {
  final RegExpMatch? front = RegExp(
    r'^---\r?\n.*?\r?\n---',
    dotAll: true,
  ).firstMatch(doc);
  if (front == null) {
    return null;
  }
  final RegExpMatch? m = RegExp(
    '^${RegExp.escape(key)}:[ \\t]*(\\d+(\\.\\d+)?)[ \\t]*\\r?\$',
    multiLine: true,
  ).firstMatch(front[0]!);
  return m == null ? null : double.parse(m[1]!);
}

double? coverageFloorOf(Workspace ws, String topic) {
  final String path = '${Plan.dirOf(topic)}/requirements.md';
  return ws.exists(path)
      ? frontmatterNumber(ws.read(path), 'coverage_floor')
      : null;
}

Future<bool> selfHostingAtHead(GitRepositoryInterface git, String topic) async {
  final String? doc = (await git.showFile(
    'HEAD',
    '${Plan.dirOf(topic)}/requirements.md',
  )).toNullable();
  return doc != null &&
      (frontmatterFlag(doc, 'self_hosting') ?? HostProfile.current.selfHosting);
}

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

  factory Plan.load(Workspace ws, String topic) {
    final String dir = dirOf(topic);
    if (!ws.exists(dir)) {
      throw GateError('no such spec: $dir');
    }
    final List<String> issues = <String>[];
    final Set<String> decisions = <String>{};
    int format = 1;
    bool selfHosting = false;
    if (ws.exists('$dir/requirements.md')) {
      selfHosting =
          frontmatterFlag(ws.read('$dir/requirements.md'), 'self_hosting') ??
          HostProfile.current.selfHosting;
    } else {
      issues.add('$dir/requirements.md is missing');
    }
    if (ws.exists('$dir/plan.md')) {
      final String doc = ws.read('$dir/plan.md');
      decisions.addAll(
        _decisionRow.allMatches(doc).map((RegExpMatch m) => m[1]!),
      );
      final RegExpMatch? front = RegExp(
        r'^---\r?\n(.*?)\r?\n---',
        dotAll: true,
      ).firstMatch(doc);
      final RegExpMatch? declared = RegExp(
        r'^format:\s*(\d+)\s*$',
        multiLine: true,
      ).firstMatch(front?[1] ?? '');
      if (declared != null) {
        format = int.parse(declared[1]!);
      }
    } else {
      issues.add('$dir/plan.md is missing');
    }

    final List<Chain> chains = <Chain>[];
    final String chainsDir = '$dir/chains';
    if (!ws.exists(chainsDir)) {
      issues.add('$dir/chains/ is missing');
    } else {
      final Iterable<FileEntry> dirs = ws.files
          .list(ws.abs(chainsDir))
          .orThrow()
          .where((FileEntry e) => e.type == EntryType.directory);
      for (final FileEntry d in dirs) {
        final String name = p.basename(d.path);
        final RegExpMatch? m = _chainDir.firstMatch(name);
        if (m == null) {
          issues.add('chain dir "$name" is not NN-slug');
          continue;
        }
        final Iterable<FileEntry> files = ws.files
            .list(d.path)
            .orThrow()
            .where((FileEntry e) => e.type == EntryType.file);
        final List<Step> steps = <Step>[];
        for (final FileEntry f in files) {
          final String base = p.basename(f.path);
          if (!base.endsWith('.md')) {
            continue;
          }
          final String rel = '$dir/chains/$name/$base';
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

  static String dirOf(String topic) => '$specsRoot/$topic';

  final String topic;

  final int format;
  final String dir;
  final List<Chain> chains;
  final Set<String> decisions;

  final bool selfHosting;

  final List<String> issues;

  String get requirements => '$dir/requirements.md';

  Chain chain(int number) => chains.firstWhere(
    (Chain c) => c.number == number,
    orElse: () => throw GateError('$topic has no chain $number'),
  );

  Step step(String id) {
    for (final Chain c in chains) {
      for (final Step s in c.steps) {
        if (s.id == id) {
          return s;
        }
      }
    }
    throw GateError('$topic has no step $id');
  }
}
