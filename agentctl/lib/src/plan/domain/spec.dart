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
    final bool selfHosting = _loadRequirements(ws, dir, issues);
    final Set<String> decisions = <String>{};
    final int format = _loadPlanDoc(ws, dir, issues, decisions);
    final List<Chain> chains = _loadChains(ws, dir, issues);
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

bool _loadRequirements(Workspace ws, String dir, List<String> issues) {
  if (!ws.exists('$dir/requirements.md')) {
    issues.add('$dir/requirements.md is missing');
    return false;
  }
  return frontmatterFlag(ws.read('$dir/requirements.md'), 'self_hosting') ??
      HostProfile.current.selfHosting;
}

int _loadPlanDoc(
  Workspace ws,
  String dir,
  List<String> issues,
  Set<String> decisions,
) {
  if (!ws.exists('$dir/plan.md')) {
    issues.add('$dir/plan.md is missing');
    return 1;
  }
  final String doc = ws.read('$dir/plan.md');
  decisions.addAll(_decisionRow.allMatches(doc).map((RegExpMatch m) => m[1]!));
  final RegExpMatch? front = RegExp(
    r'^---\r?\n(.*?)\r?\n---',
    dotAll: true,
  ).firstMatch(doc);
  final RegExpMatch? declared = RegExp(
    r'^format:\s*(\d+)\s*$',
    multiLine: true,
  ).firstMatch(front?[1] ?? '');
  return declared == null ? 1 : int.parse(declared[1]!);
}

List<Chain> _loadChains(Workspace ws, String dir, List<String> issues) {
  final String chainsDir = '$dir/chains';
  if (!ws.exists(chainsDir)) {
    issues.add('$dir/chains/ is missing');
    return <Chain>[];
  }
  final Iterable<FileEntry> dirs = ws.files
      .list(ws.abs(chainsDir))
      .orThrow()
      .where((FileEntry e) => e.type == EntryType.directory);
  final List<Chain> chains = <Chain>[];
  for (final FileEntry d in dirs) {
    final String name = p.basename(d.path);
    final RegExpMatch? m = _chainDir.firstMatch(name);
    if (m == null) {
      issues.add('chain dir "$name" is not NN-slug');
      continue;
    }
    final String chainDir = '$dir/chains/$name';
    final List<Step> steps = _loadSteps(ws, d.path, chainDir, issues);
    chains.add(Chain(int.parse(m[1]!), chainDir, steps));
  }
  return chains;
}

List<Step> _loadSteps(
  Workspace ws,
  String chainPath,
  String chainDir,
  List<String> issues,
) {
  final List<Step> steps = <Step>[];
  for (final FileEntry f in _listedFiles(ws, chainPath)) {
    final String base = p.basename(f.path);
    if (!base.endsWith('.md')) {
      continue;
    }
    final String rel = '$chainDir/$base';
    if (_stepFile.firstMatch(base) == null) {
      issues.add('$rel: step file is not CC-SS-slug.md');
      continue;
    }
    steps.add(Step.parse(rel, ws.files.read(f.path).orThrow()));
  }
  return steps;
}

Iterable<FileEntry> _listedFiles(Workspace ws, String chainPath) => ws.files
    .list(chainPath)
    .orThrow()
    .where((FileEntry e) => e.type == EntryType.file);
