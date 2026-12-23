import 'dart:io';

import 'package:analyzer/dart/analysis/results.dart';
import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:path/path.dart' as p;

final RegExp _bundleName = RegExp(r'^\.ws_bundle_\d+\.dart$');
final RegExp _annotationName = RegExp(r'^@(\w+)');
final RegExp _golden = RegExp(r'\b(goldenTest|matchesGoldenFile)\b');
final RegExp _isolatedTag = RegExp('''['"]isolated['"]''');
const Set<String> _standaloneAnnotations = <String>{
  'TestOn',
  'Skip',
  'OnPlatform',
  'Retry',
};

/// One generated entrypoint: [path] (relative to the package, posix) running
/// every file of [files] (relative to the package, posix) as a group.
class TestBundle {
  const TestBundle({
    required this.path,
    required this.files,
    required this.source,
  });

  final String path;
  final List<String> files;
  final String source;
}

/// What `ws test` hands to the test command: [bundles] to generate and the
/// [standalone] files that must compile and run alone, all relative to
/// [packageDir].
class BundlePlan {
  const BundlePlan({
    required this.packageDir,
    required this.bundles,
    required this.standalone,
  });

  final String packageDir;
  final List<TestBundle> bundles;
  final List<String> standalone;

  bool get isEmpty => bundles.isEmpty && standalone.isEmpty;

  /// The paths to pass to `flutter test` / `dart test`.
  List<String> get targets => <String>[
    for (final TestBundle b in bundles) b.path,
    ...standalone,
  ];
}

class _Member {
  _Member(this.path, this.size, this.group);

  final String path;
  final int size;
  final String group;
}

BundlePlan planBundles(
  String packageDir, {
  required int parts,
  required bool flutter,
}) {
  final Directory testDir = Directory(p.join(packageDir, 'test'));
  final List<String> standalone = <String>[];
  final Map<String, List<_Member>> byConfigDir = <String, List<_Member>>{};
  for (final String rel in _testFiles(packageDir, testDir)) {
    final File file = File(p.join(packageDir, rel));
    final String content = file.readAsStringSync();
    final _Verdict? verdict = _classify(content);
    if (verdict == null) {
      standalone.add(rel);
      continue;
    }
    final _Member m = _Member(rel, file.lengthSync(), verdict.groupArgs);
    final String dir = !flutter
        ? 'test'
        : _golden.hasMatch(content)
        ? p.posix.dirname(rel)
        : _configDir(packageDir, rel);
    (byConfigDir[dir] ??= <_Member>[]).add(m);
  }
  final List<TestBundle> bundles = <TestBundle>[];
  for (final String dir in byConfigDir.keys.toList()..sort()) {
    final List<_Member> files = byConfigDir[dir]!;
    final int k = parts < 1 ? 1 : (parts < files.length ? parts : files.length);
    final List<List<_Member>> buckets = <List<_Member>>[
      for (int i = 0; i < k; i++) <_Member>[],
    ];
    final List<int> sizes = List<int>.filled(k, 0);
    final List<_Member> bySize = <_Member>[...files]
      ..sort((_Member a, _Member b) {
        final int c = b.size.compareTo(a.size);
        return c != 0 ? c : a.path.compareTo(b.path);
      });
    for (final _Member m in bySize) {
      int target = 0;
      for (int i = 1; i < k; i++) {
        if (sizes[i] < sizes[target]) {
          target = i;
        }
      }
      buckets[target].add(m);
      sizes[target] += m.size;
    }
    for (int i = 0; i < k; i++) {
      final List<_Member> bucket = buckets[i]
        ..sort((_Member a, _Member b) => a.path.compareTo(b.path));
      final String path = '$dir/.ws_bundle_$i.dart';
      bundles.add(
        TestBundle(
          path: path,
          files: <String>[for (final _Member m in bucket) m.path],
          source: _source(dir, bucket, flutter: flutter),
        ),
      );
    }
  }
  return BundlePlan(
    packageDir: packageDir,
    bundles: bundles,
    standalone: standalone..sort(),
  );
}

void writeBundles(BundlePlan plan) {
  deleteBundles(plan.packageDir);
  for (final TestBundle b in plan.bundles) {
    File(p.join(plan.packageDir, b.path)).writeAsStringSync(b.source);
  }
}

void deleteBundles(String packageDir) {
  final Directory testDir = Directory(p.join(packageDir, 'test'));
  if (!testDir.existsSync()) {
    return;
  }
  for (final FileSystemEntity e in testDir.listSync(
    recursive: true,
    followLinks: false,
  )) {
    if (e is File && _bundleName.hasMatch(p.basename(e.path))) {
      e.deleteSync();
    }
  }
}

List<String> _testFiles(String packageDir, Directory testDir) {
  if (!testDir.existsSync()) {
    return const <String>[];
  }
  final List<String> out = <String>[];
  for (final FileSystemEntity e in testDir.listSync(
    recursive: true,
    followLinks: false,
  )) {
    if (e is! File || !e.path.endsWith('_test.dart')) {
      continue;
    }
    final List<String> segments = p.split(p.relative(e.path, from: packageDir));
    if (segments.any((String s) => s.startsWith('.'))) {
      continue;
    }
    out.add(segments.join('/'));
  }
  return out..sort();
}

String _configDir(String packageDir, String rel) {
  String dir = p.posix.dirname(rel);
  while (true) {
    if (File(p.join(packageDir, dir, 'flutter_test_config.dart'))
        .existsSync()) {
      return dir;
    }
    if (dir == 'test' || dir == '.') {
      return 'test';
    }
    dir = p.posix.dirname(dir);
  }
}

class _Verdict {
  const _Verdict(this.groupArgs);

  final String groupArgs;
}

_Verdict? _classify(String content) {
  final CompilationUnit unit;
  try {
    final ParseStringResult parsed = parseString(
      content: content,
      throwIfDiagnostics: false,
    );
    if (parsed.errors.isNotEmpty) {
      return null;
    }
    unit = parsed.unit;
  } on Object {
    return null;
  }
  if (unit.directives.any((Directive d) => d is PartOfDirective)) {
    return null;
  }
  if (!_hasBundleableMain(unit)) {
    return null;
  }
  final List<String> args = <String>[];
  final LibraryDirective? library = unit.directives
      .whereType<LibraryDirective>()
      .firstOrNull;
  for (final Annotation a in library?.metadata ?? const <Annotation>[]) {
    final String source = a.toSource();
    final String? name = _annotationName.firstMatch(source)?.group(1);
    if (_standaloneAnnotations.contains(name)) {
      return null;
    }
    if (name == 'Tags') {
      final String list = a.arguments?.arguments.firstOrNull?.toSource() ?? '';
      if (_isolatedTag.hasMatch(list)) {
        return null;
      }
      if (list.isNotEmpty) {
        args.add('tags: $list');
      }
    } else if (name == 'Timeout') {
      args.add('timeout: ${source.substring(1)}');
    }
  }
  return _Verdict(args.map((String a) => ', $a').join());
}

bool _hasBundleableMain(CompilationUnit unit) {
  for (final CompilationUnitMember m in unit.declarations) {
    if (m is! FunctionDeclaration || m.name.lexeme != 'main' || m.isGetter) {
      continue;
    }
    final FormalParameterList? params = m.functionExpression.parameters;
    final bool noRequired =
        params == null ||
        !params.parameters.any((FormalParameter f) => f.isRequired);
    final bool sync =
        !m.functionExpression.body.isAsynchronous &&
        !(m.returnType?.toSource().startsWith('Future') ?? false);
    return noRequired && sync;
  }
  return false;
}

String _source(String dir, List<_Member> files, {required bool flutter}) {
  final StringBuffer b = StringBuffer()
    ..writeln('// ignore_for_file: type=lint')
    ..writeln()
    ..writeln(
      flutter
          ? "import 'package:flutter_test/flutter_test.dart';"
          : "import 'package:test/test.dart';",
    )
    ..writeln();
  for (int i = 0; i < files.length; i++) {
    b.writeln("import '${_quoted(_importPath(dir, files[i].path))}' as t$i;");
  }
  b
    ..writeln()
    ..writeln('void main() {');
  for (int i = 0; i < files.length; i++) {
    b.writeln(
      "  group('${_quoted(files[i].path)}', t$i.main${files[i].group});",
    );
  }
  b.writeln('}');
  return b.toString();
}

String _importPath(String dir, String file) =>
    p.posix.relative(file, from: dir);

String _quoted(String path) =>
    path.replaceAll(r'\', r'\\').replaceAll("'", r"\'").replaceAll(r'$', r'\$');
