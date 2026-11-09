import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:yaml/yaml.dart';

import 'package_deps.dart';

part 'step.freezed.dart';

/// A test file a step must start from, and the case names it must contain.
@freezed
abstract class TestSpec with _$TestSpec {
  const factory TestSpec({required String file, required List<String> cases}) =
      _TestSpec;
}

/// One `CC-SS-slug.md` step file. Fields are read leniently; [issues] holds
/// what `plan-check` reports.
@freezed
abstract class Step with _$Step {
  const Step._();

  const factory Step({
    /// Repository-relative path of the step file.
    required String path,
    required Map<String, Object?> fields,
    required String body,
    required List<String> issues,
  }) = _Step;

  factory Step.parse(String path, String content) {
    final issues = <String>[];
    final match = RegExp(
      r'^---\r?\n(.*?)\r?\n---\r?\n?(.*)$',
      dotAll: true,
    ).firstMatch(content);
    if (match == null) {
      return Step(
        path: path,
        fields: const {},
        body: content,
        issues: ['missing YAML frontmatter'],
      );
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
    return Step(
      path: path,
      fields: fields,
      body: match.group(2)!,
      issues: issues,
    );
  }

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

  /// `version:` per package.
  Map<String, String> get versions {
    final v = fields['version'];
    if (v is Map) return {for (final e in v.entries) '${e.key}': '${e.value}'};
    if (v == null || packages.length != 1) return const {};
    return {packages.single: '$v'.trim()};
  }

  /// `deps:` per package.
  Map<String, PackageDeps> get deps {
    final d = fields['deps'];
    if (d is! Map) return const {};
    if (packages.length == 1) return {packages.single: _packageDeps(d)};
    return {
      for (final e in d.entries)
        if (e.value is Map) '${e.key}': _packageDeps(e.value! as Map),
    };
  }

  /// Whether the deps phase has anything to apply.
  bool get declaresDeps =>
      versions.isNotEmpty || deps.values.any((d) => !d.isEmpty);

  int get chain => int.tryParse(id.split('-').first) ?? -1;

  List<TestSpec> get tests {
    final raw = fields['tests'];
    if (raw is! List) return const [];
    return [
      for (final t in raw)
        if (t is Map)
          TestSpec(
            file: '${t['file'] ?? ''}',
            cases: [
              if (t['cases'] is List)
                for (final c in t['cases'] as List) '$c',
            ],
          ),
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

  static PackageDeps _packageDeps(Map<Object?, Object?> m) => PackageDeps(
    add: [
      if (m['add'] is List)
        for (final e in m['add']! as List) '$e',
    ],
    remove: [
      if (m['remove'] is List)
        for (final e in m['remove']! as List) '$e',
    ],
    upgrade: [
      if (m['upgrade'] is List)
        for (final e in m['upgrade']! as List) '$e',
    ],
  );

  static Object? _plain(Object? v) => switch (v) {
    YamlMap m => {for (final e in m.entries) '${e.key}': _plain(e.value)},
    YamlList l => [for (final e in l) _plain(e)],
    _ => v,
  };
}
