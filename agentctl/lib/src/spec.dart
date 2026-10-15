import 'package:agentctl/src/core/failure_bridge.dart';
import 'package:agentctl/src/workspace/domain/file_store.dart';
import 'package:path/path.dart' as p;
import 'package:yaml/yaml.dart';

import 'result.dart';
import 'workspace.dart';

const tddModes = {'strict', 'behaviour', 'none', 'characterize', 'refactor'};
const runnerModes = {'agent', 'human'};

final _chainDir = RegExp(r'^(\d\d)-[a-z0-9_-]+$');
final _stepFile = RegExp(r'^(\d\d)-(\d\d)-[a-z0-9_-]+\.md$');
final _decisionRow = RegExp(r'^\|\s*\**(D\d+)\**\s*\|', multiLine: true);

/// A test file a step must start from, and the case names it must contain.
class TestSpec {
  const TestSpec(this.file, this.cases);

  final String file;
  final List<String> cases;
}

/// One `CC-SS-slug.md` step file. Fields are read leniently; [issues] holds
/// what `plan-check` reports.
class Step {
  Step._(this.path, this.fields, this.body, this.issues);

  factory Step.parse(String path, String content) {
    final issues = <String>[];
    final match = RegExp(
      r'^---\r?\n(.*?)\r?\n---\r?\n?(.*)$',
      dotAll: true,
    ).firstMatch(content);
    if (match == null) {
      return Step._(path, const {}, content, ['missing YAML frontmatter']);
    }
    Map<String, Object?> fields = const {};
    try {
      final yaml = loadYaml(match.group(1)!);
      if (yaml is YamlMap) {
        fields = {for (final e in yaml.entries) '${e.key}': _plain(e.value)};
      } else {
        issues.add('frontmatter is not a map');
      }
    } on YamlException catch (e) {
      issues.add('frontmatter YAML: ${e.message}');
    }
    return Step._(path, fields, match.group(2)!, issues);
  }

  /// Repository-relative path of the step file.
  final String path;
  final Map<String, Object?> fields;
  final String body;
  final List<String> issues;

  String get id => _string('id');
  String get title => _string('title');
  String get tdd => _string('tdd');
  String get commit => _string('commit');
  String get stubs => _string('stubs');

  /// Whether red expects `tdd-stub` throws: a `stubs:` block that says
  /// `not a tdd-stub` declares signature-only changes the body keeps working.
  bool get stubsThrow => stubs.isNotEmpty && !stubs.contains('not a tdd-stub');

  /// Who runs the step: `agent` (default) or `human` (an interactive session).
  String get runner {
    final v = _string('runner');
    return v.isEmpty ? 'agent' : v;
  }

  bool get isHuman => runner == 'human';
  List<String> get packages => _strings('packages');
  List<String> get decisions => _strings('decisions');
  List<String> get read => _strings('read');
  List<String> get verify => _strings('verify');

  /// The hand-written `lib/` files the step creates or changes.
  List<String> get files => _strings('files');

  /// One existing test file whose harness the test-writer copies.
  String get exemplar => _string('exemplar');

  /// Cases that pin behaviour the code already has: red lets them pass.
  List<String> get passesAtRed => _strings('passes_at_red');

  /// Regexes that must not match any line the step adds.
  List<String> get forbid => _strings('forbid');

  /// Regexes that must also not match any test line the step adds.
  List<String> get forbidTests => _strings('forbid_tests');

  /// Golden test files (`<pkg>/test/goldens/**_golden_test.dart`) whose PNGs
  /// this step may create or change. The test-writer writes them in red; the
  /// orchestrator renders their PNGs in the snap phase.
  List<String> get goldens => _strings('goldens');

  /// Benchmark files (`<pkg>/benchmark/**_benchmark.dart`) this step adds or
  /// changes. Report-only: they never gate.
  List<String> get bench => _strings('bench');

  int get chain => int.tryParse(id.split('-').first) ?? -1;

  List<TestSpec> get tests {
    final raw = fields['tests'];
    if (raw is! List) return const [];
    return [
      for (final t in raw)
        if (t is Map)
          TestSpec('${t['file'] ?? ''}', [
            if (t['cases'] is List)
              for (final c in t['cases'] as List) '$c',
          ]),
    ];
  }

  /// Conventional-commit scope of [commit], e.g. `card` in `feat(card): x`.
  String? get scope => RegExp(r'^\w+\(([^)]+)\)').firstMatch(commit)?.group(1);

  String _string(String key) {
    final v = fields[key];
    return v == null ? '' : '$v'.trim();
  }

  List<String> _strings(String key) {
    final v = fields[key];
    if (v is List) return [for (final e in v) '$e'];
    return const [];
  }

  static Object? _plain(Object? v) => switch (v) {
    YamlMap m => {for (final e in m.entries) '${e.key}': _plain(e.value)},
    YamlList l => [for (final e in l) _plain(e)],
    _ => v,
  };
}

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

/// [frontmatterFlag] `self_hosting` of the requirements committed at `HEAD`;
/// false when the file is missing there.
Future<bool> selfHostingAtHead(Workspace ws, String topic) async {
  final r = await ws.git(['show', 'HEAD:${Plan.dirOf(topic)}/requirements.md']);
  return r.ok && (frontmatterFlag(r.stdout, 'self_hosting') ?? false);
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
