import 'package:agentctl/src/plan/domain/entities/package_deps.dart';
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:yaml/yaml.dart';

part 'step.freezed.dart';

@freezed
abstract class TestSpec with _$TestSpec {
  const factory TestSpec({required String file, required List<String> cases}) =
      _TestSpec;
}

@freezed
abstract class CarriedDiagnostic with _$CarriedDiagnostic {
  const factory CarriedDiagnostic({
    required String rule,
    required String file,
    required String clearedBy,
  }) = _CarriedDiagnostic;
}

@freezed
abstract class Step with _$Step {
  const factory Step({
    required String path,
    required Map<String, Object?> fields,
    required String body,
    required List<String> issues,
  }) = _Step;
  const Step._();

  factory Step.parse(String path, String content) {
    final List<String> issues = <String>[];
    final RegExpMatch? match = RegExp(
      r'^---\r?\n(.*?)\r?\n---\r?\n?(.*)$',
      dotAll: true,
    ).firstMatch(content);
    if (match == null) {
      return Step(
        path: path,
        fields: const <String, Object?>{},
        body: content,
        issues: <String>['missing YAML frontmatter'],
      );
    }
    Map<String, Object?> fields = const <String, Object?>{};
    try {
      final Object? yaml = loadYaml(match.group(1)!);
      if (yaml is YamlMap) {
        fields = <String, Object?>{
          for (final MapEntry<dynamic, dynamic> e in yaml.entries)
            '${e.key}': _plain(e.value),
        };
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

  bool get stubsThrow => stubs.isNotEmpty && !stubs.contains('not a tdd-stub');

  String get runner {
    final String v = _string('runner');
    return v.isEmpty ? 'agent' : v;
  }

  bool get isHuman => runner == 'human';
  List<String> get packages => _strings('packages');
  List<String> get decisions => _strings('decisions');
  List<String> get read => _strings('read');
  List<String> get verify => _strings('verify');

  List<String> get files => _strings('files');

  String get exemplar => _string('exemplar');

  List<String> get passesAtRed => _strings('passes_at_red');

  List<String> get forbid => _strings('forbid');

  List<String> get forbidTests => _strings('forbid_tests');

  List<String> get goldens => _strings('goldens');

  List<String> get bench => _strings('bench');

  Map<String, List<String>> get covers {
    final Object? v = fields['covers'];
    if (v is! Map) {
      return const <String, List<String>>{};
    }
    return <String, List<String>>{
      for (final MapEntry<dynamic, dynamic> e in v.entries)
        '${e.key}': e.value is List
            ? <String>[for (final Object? s in e.value! as List<Object?>) '$s']
            : <String>['${e.value}'],
    };
  }

  Map<String, String> get innerTests {
    final Object? raw = fields['tests'];
    if (raw is! List) {
      return const <String, String>{};
    }
    return <String, String>{
      for (final Object? t in raw)
        if (t is Map &&
            t['file'] != null &&
            '${t['inner'] ?? ''}'.trim().isNotEmpty)
          '${t['file']}': '${t['inner']}'.trim(),
    };
  }

  List<String> get removesTests => _removes('tests');

  List<String> get removesPonytails => _removes('ponytails');

  List<String> get removesFiles => _removes('files');

  List<String> get deletes => _strings('deletes');

  Map<String, String> get moves {
    final Object? v = fields['moves'];
    if (v is! Map) {
      return const <String, String>{};
    }
    return <String, String>{
      for (final MapEntry<dynamic, dynamic> e in v.entries)
        '${e.key}': '${e.value}',
    };
  }

  Map<String, List<String>> get exports {
    final Object? v = fields['exports'];
    if (v is! Map) {
      return const <String, List<String>>{};
    }
    return <String, List<String>>{
      for (final MapEntry<dynamic, dynamic> e in v.entries)
        if (e.value is List)
          '${e.key}': <String>[
            for (final Object? s in e.value! as List<Object?>) '$s',
          ],
    };
  }

  Map<String, String> get versions {
    final Object? v = fields['version'];
    if (v is Map) {
      return <String, String>{
        for (final MapEntry<dynamic, dynamic> e in v.entries)
          '${e.key}': '${e.value}',
      };
    }
    if (v == null || packages.length != 1) {
      return const <String, String>{};
    }
    return <String, String>{packages.single: '$v'.trim()};
  }

  Map<String, PackageDeps> get deps {
    final Object? d = fields['deps'];
    if (d is! Map) {
      return const <String, PackageDeps>{};
    }
    if (packages.length == 1) {
      return <String, PackageDeps>{packages.single: _packageDeps(d)};
    }
    return <String, PackageDeps>{
      for (final MapEntry<dynamic, dynamic> e in d.entries)
        if (e.value is Map)
          '${e.key}': _packageDeps(e.value! as Map<Object?, Object?>),
    };
  }

  bool get declaresDeps =>
      versions.isNotEmpty || deps.values.any((PackageDeps d) => !d.isEmpty);

  int get chain => int.tryParse(id.split('-').first) ?? -1;

  List<CarriedDiagnostic> get carries {
    final Object? raw = fields['carries'];
    if (raw is! List) {
      return const <CarriedDiagnostic>[];
    }
    String text(Map<Object?, Object?> m, String key) =>
        m[key] == null ? '' : '${m[key]}'.trim();
    return <CarriedDiagnostic>[
      for (final Object? e in raw)
        if (e is Map)
          CarriedDiagnostic(
            rule: text(e, 'rule'),
            file: text(e, 'file'),
            clearedBy: text(e, 'cleared_by'),
          ),
    ];
  }

  List<TestSpec> get tests {
    final Object? raw = fields['tests'];
    if (raw is! List) {
      return const <TestSpec>[];
    }
    return <TestSpec>[
      for (final Object? t in raw)
        if (t is Map)
          TestSpec(
            file: '${t['file'] ?? ''}',
            cases: <String>[
              if (t['cases'] is List)
                for (final Object? c in t['cases'] as List<Object?>) '$c',
            ],
          ),
    ];
  }

  String? get scope => RegExp(r'^\w+\(([^)]+)\)').firstMatch(commit)?.group(1);

  String _string(String key) {
    final Object? v = fields[key];
    return v == null ? '' : '$v'.trim();
  }

  List<String> _strings(String key) {
    final Object? v = fields[key];
    if (v is List) {
      return <String>[for (final Object? e in v) '$e'];
    }
    return const <String>[];
  }

  List<String> _removes(String key) {
    final Object? removes = fields['removes'];
    final Object? list = removes is Map ? removes[key] : null;
    return list is List
        ? <String>[for (final Object? e in list) '$e']
        : const <String>[];
  }

  static PackageDeps _packageDeps(Map<Object?, Object?> m) => PackageDeps(
    add: <String>[
      if (m['add'] is List)
        for (final Object? e in m['add']! as List<Object?>) '$e',
    ],
    remove: <String>[
      if (m['remove'] is List)
        for (final Object? e in m['remove']! as List<Object?>) '$e',
    ],
    upgrade: <String>[
      if (m['upgrade'] is List)
        for (final Object? e in m['upgrade']! as List<Object?>) '$e',
    ],
  );

  static Object? _plain(Object? v) => switch (v) {
    YamlMap m => <String, Object?>{
      for (final MapEntry<dynamic, dynamic> e in m.entries)
        '${e.key}': _plain(e.value),
    },
    YamlList l => <Object?>[for (final Object? e in l) _plain(e)],
    _ => v,
  };
}
