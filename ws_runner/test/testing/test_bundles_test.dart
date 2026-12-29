import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:test/test.dart';
import 'package:ws_runner/ws_runner.dart';

class _RecordingHostFiles implements HostFiles {
  final List<String> paths = <String>[];

  @override
  File file(String path) {
    paths.add(path);
    return File(path);
  }

  @override
  Directory directory(String path) {
    paths.add(path);
    return Directory(path);
  }
}

void main() {
  late Directory tmp;
  late String pkg;

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('ws_bundles_');
    pkg = tmp.path;
  });
  tearDown(() => tmp.deleteSync(recursive: true));

  void write(String rel, [String content = 'void main() {}\n']) =>
      File(p.join(pkg, rel))
        ..createSync(recursive: true)
        ..writeAsStringSync(content);

  BundlePlan plan({int parts = 2, bool flutter = true}) =>
      planBundles(pkg, parts: parts, flutter: flutter);

  test('bundles plain files into test/ and imports flutter_test for flutter packages', () {
    write('test/a_test.dart');
    write('test/sub/b_test.dart');
    final BundlePlan result = plan(parts: 1);
    expect(result.standalone, isEmpty);
    expect(result.bundles.single.path, 'test/.ws_bundle_0.dart');
    expect(result.bundles.single.files, <String>[
      'test/a_test.dart',
      'test/sub/b_test.dart',
    ]);
    final String source = result.bundles.single.source;
    expect(
      source,
      contains("import 'package:flutter_test/flutter_test.dart';"),
    );
    expect(source, contains("import 'a_test.dart' as t0;"));
    expect(source, contains("import 'sub/b_test.dart' as t1;"));
    expect(source, contains("group('test/a_test.dart', t0.main);"));
    expect(source, contains("group('test/sub/b_test.dart', t1.main);"));
    expect(source, contains('ignore_for_file: type=lint'));
  });

  test(
    'dart packages import package:test and ignore flutter_test_config.dart',
    () {
      write('test/a_test.dart');
      write('test/sub/flutter_test_config.dart');
      write('test/sub/b_test.dart');
      final BundlePlan result = plan(parts: 1, flutter: false);
      expect(result.bundles.single.path, 'test/.ws_bundle_0.dart');
      expect(
        result.bundles.single.source,
        contains("import 'package:test/test.dart';"),
      );
    },
  );

  test('groups flutter files by their nearest flutter_test_config.dart', () {
    write('test/flutter_test_config.dart');
    write('test/a_test.dart');
    write('test/golden/flutter_test_config.dart');
    write('test/golden/b_test.dart');
    write('test/golden/deep/c_test.dart');
    write('test/other/d_test.dart');
    final Map<String, List<String>> byPath = <String, List<String>>{
      for (final TestBundle b in plan(parts: 1).bundles) b.path: b.files,
    };
    expect(byPath, <String, List<String>>{
      'test/.ws_bundle_0.dart': <String>[
        'test/a_test.dart',
        'test/other/d_test.dart',
      ],
      'test/golden/.ws_bundle_0.dart': <String>[
        'test/golden/b_test.dart',
        'test/golden/deep/c_test.dart',
      ],
    });
    final TestBundle nested = plan(parts: 1).bundles
        .firstWhere((TestBundle b) => b.path.startsWith('test/golden'));
    expect(nested.source, contains("import 'b_test.dart' as t0;"));
    expect(nested.source, contains("import 'deep/c_test.dart' as t1;"));
    expect(
      nested.source,
      contains("group('test/golden/b_test.dart', t0.main);"),
    );
  });

  test('files that match goldens bundle in their own directory', () {
    write('test/flutter_test_config.dart');
    write('test/a_test.dart');
    write(
      'test/goldens/widgets/b_test.dart',
      'void main() { goldenTest("b", fileName: "b", builder: () {}); }\n',
    );
    write(
      'test/goldens/widgets/c_test.dart',
      'void main() { expect(1, matchesGoldenFile("c.png")); }\n',
    );
    final Map<String, List<String>> byPath = <String, List<String>>{
      for (final TestBundle b in plan(parts: 1).bundles) b.path: b.files,
    };
    expect(byPath, <String, List<String>>{
      'test/.ws_bundle_0.dart': <String>['test/a_test.dart'],
      'test/goldens/widgets/.ws_bundle_0.dart': <String>[
        'test/goldens/widgets/b_test.dart',
        'test/goldens/widgets/c_test.dart',
      ],
    });
  });

  test('TestOn, Skip, OnPlatform, Retry and isolated tags run standalone', () {
    write('test/on_test.dart', "@TestOn('vm')\nlibrary;\nvoid main() {}\n");
    write('test/skip_test.dart', "@Skip('x')\nlibrary;\nvoid main() {}\n");
    write(
      'test/plat_test.dart',
      "@OnPlatform({'mac-os': Skip()})\nlibrary;\nvoid main() {}\n",
    );
    write('test/retry_test.dart', '@Retry(2)\nlibrary;\nvoid main() {}\n');
    write(
      'test/iso_test.dart',
      "@Tags(['golden', 'isolated'])\nlibrary;\nvoid main() {}\n",
    );
    write('test/ok_test.dart');
    final BundlePlan result = plan();
    expect(result.standalone, <String>[
      'test/iso_test.dart',
      'test/on_test.dart',
      'test/plat_test.dart',
      'test/retry_test.dart',
      'test/skip_test.dart',
    ]);
    expect(result.bundles.single.files, <String>['test/ok_test.dart']);
    expect(result.targets, <String>[
      'test/.ws_bundle_0.dart',
      ...result.standalone,
    ]);
  });

  test('files without a usable main, part files and unparsable files run standalone', () {
    write('test/args_test.dart', 'void main(List<String> a) {}\n');
    write('test/none_test.dart', 'void helper() {}\n');
    write('test/async_test.dart', 'Future<void> main() async {}\n');
    write('test/part_test.dart', "part of 'x.dart';\nvoid main() {}\n");
    write('test/broken_test.dart', 'void main( {\n');
    write('test/optional_test.dart', 'void main([List<String>? a]) {}\n');
    final BundlePlan result = plan();
    expect(result.standalone, <String>[
      'test/args_test.dart',
      'test/async_test.dart',
      'test/broken_test.dart',
      'test/none_test.dart',
      'test/part_test.dart',
    ]);
    expect(result.bundles.single.files, <String>['test/optional_test.dart']);
  });

  test('Tags and Timeout become group arguments', () {
    write(
      'test/t_test.dart',
      "@Tags(['golden'])\n@Timeout(Duration(seconds: 90))\nlibrary;\nvoid main() {}\n",
    );
    write('test/f_test.dart', '@Timeout.factor(2)\nlibrary;\nvoid main() {}\n');
    final String source = plan(parts: 1).bundles.single.source;
    expect(
      source,
      contains(
        "group('test/f_test.dart', t0.main, timeout: Timeout.factor(2));",
      ),
    );
    expect(
      source,
      contains(
        "group('test/t_test.dart', t1.main, tags: ['golden'], "
        'timeout: Timeout(Duration(seconds: 90)));',
      ),
    );
  });

  test('splits into min(parts, files) bundles balanced by size', () {
    write('test/big_test.dart', 'void main() {}\n${'// x\n' * 100}');
    write('test/m1_test.dart', 'void main() {}\n${'// x\n' * 40}');
    write('test/m2_test.dart', 'void main() {}\n${'// x\n' * 40}');
    write('test/m3_test.dart', 'void main() {}\n${'// x\n' * 15}');
    final List<TestBundle> bundles = plan().bundles;
    expect(bundles.map((TestBundle b) => b.path), <String>[
      'test/.ws_bundle_0.dart',
      'test/.ws_bundle_1.dart',
    ]);
    expect(bundles[0].files, <String>['test/big_test.dart']);
    expect(bundles[1].files, <String>[
      'test/m1_test.dart',
      'test/m2_test.dart',
      'test/m3_test.dart',
    ]);
    expect(plan(parts: 9).bundles, hasLength(4));
  });

  test('skips hidden path segments and generated bundles', () {
    write('test/a_test.dart');
    write('test/.hidden/b_test.dart');
    write('test/.ws_bundle_0.dart');
    write('test/.c_test.dart');
    expect(plan().bundles.single.files, <String>['test/a_test.dart']);
  });

  test(
    'writeBundles writes the sources and deleteBundles removes every bundle',
    () {
      write('test/a_test.dart');
      write('test/sub/flutter_test_config.dart');
      write('test/sub/b_test.dart');
      write('test/.ws_bundle_7.dart', 'stale');
      final BundlePlan result = plan(parts: 1);
      writeBundles(result);
      expect(File(p.join(pkg, 'test/.ws_bundle_7.dart')).existsSync(), isFalse);
      for (final TestBundle b in result.bundles) {
        expect(File(p.join(pkg, b.path)).readAsStringSync(), b.source);
      }
      deleteBundles(pkg);
      expect(
        Directory(p.join(pkg, 'test'))
            .listSync(recursive: true)
            .where((FileSystemEntity e) => e.path.contains('.ws_bundle_')),
        isEmpty,
      );
      expect(File(p.join(pkg, 'test/a_test.dart')).existsSync(), isTrue);
    },
  );

  test('a package without tests plans nothing', () {
    expect(plan().isEmpty, isTrue);
  });

  test('plain packages keep golden files in test/ with the others', () {
    write('test/a_test.dart');
    write(
      'test/goldens/w/b_test.dart',
      'void main() { goldenTest("b", fileName: "b", builder: () {}); }\n',
    );
    final BundlePlan result = plan(parts: 1, flutter: false);
    expect(result.bundles.map((TestBundle b) => b.path), <String>[
      'test/.ws_bundle_0.dart',
    ]);
    expect(result.bundles.single.files, <String>[
      'test/a_test.dart',
      'test/goldens/w/b_test.dart',
    ]);
  });

  test('zero parts still bundle every file into one entrypoint', () {
    write('test/a_test.dart');
    write('test/b_test.dart');
    final BundlePlan result = plan(parts: 0);
    expect(result.bundles.map((TestBundle b) => b.path), <String>[
      'test/.ws_bundle_0.dart',
    ]);
    expect(result.bundles.single.files, <String>[
      'test/a_test.dart',
      'test/b_test.dart',
    ]);
  });

  test('bundles are listed by directory, then by part', () {
    write('test/flutter_test_config.dart');
    write('test/a_test.dart');
    write('test/b_test.dart');
    write('test/golden/flutter_test_config.dart');
    write('test/golden/c_test.dart');
    final BundlePlan result = plan();
    expect(result.bundles.map((TestBundle b) => b.path), <String>[
      'test/.ws_bundle_0.dart',
      'test/.ws_bundle_1.dart',
      'test/golden/.ws_bundle_0.dart',
    ]);
    expect(result.bundles[0].files, <String>['test/a_test.dart']);
    expect(result.bundles[1].files, <String>['test/b_test.dart']);
    expect(result.bundles[2].files, <String>['test/golden/c_test.dart']);
    expect(result.targets, <String>[
      'test/.ws_bundle_0.dart',
      'test/.ws_bundle_1.dart',
      'test/golden/.ws_bundle_0.dart',
    ]);
  });

  test(
    'quotes and dollar signs in file names are escaped in the entrypoint',
    () {
      write("test/it's_test.dart");
      write(r'test/a$b_test.dart');
      final String source = plan(parts: 1).bundles.single.source;
      expect(source, contains(r"import 'a\$b_test.dart' as t0;"));
      expect(source, contains(r"import 'it\'s_test.dart' as t1;"));
      expect(source, contains(r"group('test/a\$b_test.dart', t0.main);"));
      expect(source, contains(r"group('test/it\'s_test.dart', t1.main);"));
    },
  );

  test(
    'other library annotations and an empty Tags list keep a file bundled',
    () {
      write(
        'test/d_test.dart',
        "@Deprecated('old')\nlibrary;\nvoid main() {}\n",
      );
      write('test/e_test.dart', '@Tags([])\nlibrary;\nvoid main() {}\n');
      final BundlePlan result = plan(parts: 1, flutter: false);
      expect(result.standalone, isEmpty);
      final String source = result.bundles.single.source;
      expect(source, contains("group('test/d_test.dart', t0.main);"));
      expect(source, contains("group('test/e_test.dart', t1.main, tags: []);"));
    },
  );

  test('a main with required named parameters, a Future return or only a getter runs standalone', () {
    write('test/req_test.dart', 'void main({required int n}) {}\n');
    write('test/fut_test.dart', 'Future<void> main() {}\n');
    write('test/getter_test.dart', 'int get main => 1;\n');
    write('test/named_test.dart', 'void main({int? n}) {}\n');
    final BundlePlan result = plan(parts: 1);
    expect(result.standalone, <String>[
      'test/fut_test.dart',
      'test/getter_test.dart',
      'test/req_test.dart',
    ]);
    expect(result.bundles.single.files, <String>['test/named_test.dart']);
  });

  test('deleteBundles tolerates a package without a test directory', () {
    expect(() => deleteBundles(pkg), returnsNormally);
  });

  test('reads and writes the package files through the given HostFiles', () {
    write('test/a_test.dart');
    final _RecordingHostFiles files = _RecordingHostFiles();
    final BundlePlan result = planBundles(
      pkg,
      parts: 1,
      flutter: true,
      files: files,
    );
    writeBundles(result, files: files);
    deleteBundles(pkg, files: files);
    expect(
      files.paths,
      containsAll(<String>[
        p.join(pkg, 'test'),
        p.join(pkg, 'test', 'a_test.dart'),
        p.join(pkg, 'test', '.ws_bundle_0.dart'),
      ]),
    );
  });
}
