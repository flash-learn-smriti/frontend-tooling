import 'package:agentctl/src/core/dart_source.dart';
import 'package:agentctl/src/plan/domain/spec.dart';
import 'package:agentctl/src/workspace/domain/file_store.dart';
import 'package:agentctl/src/workspace/domain/host_profile.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:path/path.dart' as p;
import 'package:ws_runner/ws_runner.dart';
import 'package:yaml/yaml.dart';

const String _testSupportImport = 'package:test_support/test_support.dart';

String sharedSupportSection(Workspace ws, Step step) {
  final List<String> dirs = <String>[
    for (final String name in step.packages) ?ws.packageDir(name),
  ];
  final String? testSupportLib = HostProfile.current.testSupportLib;
  final Map<String, String> support = _readFiles(
    ws,
    testSupportLib != null &&
            dirs.any((String dir) => _usesTestSupport(ws, dir))
        ? _dartFiles(ws, testSupportLib)
        : const <String>[],
  );
  final List<String> shared = <String>[
    for (final String text in support.values) ...sharedTestNames(text),
  ];
  return <String>[
    for (final String dir in dirs) ..._packageBullets(ws, step, dir),
    if (shared.isNotEmpty) _bullet(_testSupportImport, shared),
  ].join('\n');
}

bool _usesTestSupport(Workspace ws, String dir) {
  final Object? doc = loadYaml(ws.read('$dir/pubspec.yaml'));
  return doc is YamlMap &&
      <String>['dependencies', 'dev_dependencies'].any(
        (String section) => switch (doc[section]) {
          final YamlMap deps => deps.containsKey('test_support'),
          _ => false,
        },
      );
}

List<String> _packageBullets(Workspace ws, Step step, String dir) {
  final String base = step.tests
      .map((TestSpec t) => t.file)
      .where((String file) => p.posix.isWithin(dir, file))
      .map(p.posix.dirname)
      .firstWhere((_) => true, orElse: () => '$dir/test');
  final String config = '$dir/test/flutter_test_config.dart';
  final List<String> files = <String>[
    ..._dartFiles(ws, '$dir/test/support'),
    if (ws.exists(config)) config,
  ]..sort();
  return _bulletsFor(base, _readFiles(ws, files));
}

List<String> _bulletsFor(String base, Map<String, String> sources) => <String>[
  for (final MapEntry<String, String> source in sources.entries)
    if (sharedTestNames(source.value) case final List<String> names
        when names.isNotEmpty)
      _bullet(p.posix.relative(source.key, from: base), names),
];

Map<String, String> _readFiles(Workspace ws, Iterable<String> files) =>
    <String, String>{for (final String file in files) file: ws.read(file)};

String _bullet(String uri, List<String> names) =>
    "- `import '$uri';` — ${names.map((String n) => '`$n`').join(', ')}";

List<String> _dartFiles(Workspace ws, String dir) => <String>[
  for (final FileEntry entry
      in ws.files
          .list(ws.abs(dir), recursive: true)
          .fold<List<FileEntry>>(
            (_) => const <FileEntry>[],
            (List<FileEntry> e) => e,
          ))
    if (entry.type == EntryType.file &&
        entry.path.endsWith('.dart') &&
        !isGenerated(entry.path))
      p.posix.relative(entry.path, from: ws.root),
]..sort();
