import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:test/test.dart';
import 'package:ws_runner/ws_runner.dart';

final class _RecordingFiles implements HostFiles {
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

const String _kFile = 'packages/a/lib/src/foo.dart';
const String _kConfig = 'packages/a/lib/di/configure_dependencies.config.dart';
const String _kOther = 'packages/a/lib/di/other.config.dart';
const String _kModule = 'packages/a/lib/di/configure_dependencies.module.dart';
const String _kAppFile = 'apps/smriti/lib/src/foo.dart';
const String _kAppConfig = 'apps/smriti/lib/di/configure.config.dart';

const String _kHeader = "import 'package:injectable/injectable.dart';\n\n";

String _annotated(String annotation, String name) =>
    '$_kHeader$annotation\nclass $name {}\n';

String _config(String body) => 'void init(GetIt gh) {\n$body\n}\n';

String _registers(String name) =>
    '  gh.lazySingleton<_i1.$name>(() => _i1.$name());';

List<LintViolation> _violations(Map<String, String> sources) =>
    LintEngine(<LintRule>[StaleCodegenRule()]).run(sources);

List<int> _lines(Map<String, String> sources) => <int>[
  for (final LintViolation v in _violations(sources)) v.line,
];

void main() {
  test('has the id, a guide path and is cross-file', () {
    final StaleCodegenRule rule = StaleCodegenRule();
    expect(rule.id, 'smriti/stale-codegen');
    expect(rule.guide, 'docs/guides/dependency_injection.md#Annotations');
    expect(rule.crossFile, isTrue);
  });

  test('a class registered in the package config is clean', () {
    expect(
      _lines(<String, String>{
        _kFile: _annotated('@lazySingleton', 'Foo'),
        _kConfig: _config(_registers('Foo')),
      }),
      isEmpty,
    );
  });

  test('a class missing from the package config is a violation on its '
      'annotation line', () {
    final List<LintViolation> v = _violations(<String, String>{
      _kFile: _annotated('@lazySingleton', 'Foo'),
      _kConfig: _config(_registers('Bar')),
    });
    expect(v, hasLength(1));
    expect(v.single.rule, 'smriti/stale-codegen');
    expect(v.single.path, _kFile);
    expect(v.single.line, 3);
    expect(
      v.single.message,
      'Foo carries an injectable annotation but $_kConfig does not register '
      'it; run just codegen and commit the config',
    );
  });

  test(
    'Injectable(as: X) passes when the annotated class name is registered',
    () {
      expect(
        _lines(<String, String>{
          _kFile: _annotated('@Injectable(as: FooBase)', 'FooImpl'),
          _kConfig: _config(_registers('FooImpl')),
        }),
        isEmpty,
      );
    },
  );

  test('every injectable annotation form is checked', () {
    const String source =
        '$_kHeader'
        '@injectable\nclass A {}\n'
        '@singleton\nclass B {}\n'
        '@Singleton()\nclass C {}\n';
    expect(
      _lines(<String, String>{
        _kFile: source,
        _kConfig: _config(_registers('Other')),
      }),
      <int>[3, 5, 7],
    );
  });

  test('a package with no *.config.dart is a violation', () {
    final List<LintViolation> v = _violations(<String, String>{
      _kFile: _annotated('@lazySingleton', 'Foo'),
    });
    expect(v, hasLength(1));
    expect(v.single.line, 3);
    expect(v.single.message, contains('has no generated DI config'));
  });

  test('a class registered in a *.module.dart is clean', () {
    expect(
      _lines(<String, String>{
        _kFile: _annotated('@lazySingleton', 'Foo'),
        _kModule: _config(_registers('Foo')),
      }),
      isEmpty,
    );
  });

  test('a package with only a *.module.dart lacking the class fails', () {
    final List<LintViolation> v = _violations(<String, String>{
      _kFile: _annotated('@lazySingleton', 'Foo'),
      _kModule: _config(_registers('Bar')),
    });
    expect(v, hasLength(1));
    expect(v.single.line, 3);
    expect(
      v.single.message,
      'Foo carries an injectable annotation but $_kModule does not register '
      'it; run just codegen and commit the config',
    );
  });

  test('a class registered in any of the package config files is clean', () {
    expect(
      _lines(<String, String>{
        _kFile: _annotated('@lazySingleton', 'Foo'),
        _kConfig: _config(_registers('Bar')),
        _kOther: _config(_registers('Foo')),
      }),
      isEmpty,
    );
  });

  test('a registration in another package does not count', () {
    expect(
      _lines(<String, String>{
        _kFile: _annotated('@lazySingleton', 'Foo'),
        _kConfig: _config(_registers('Bar')),
        'packages/b/lib/di/configure.config.dart': _config(_registers('Foo')),
      }),
      <int>[3],
    );
  });

  test('a class name only a prefix of a registered name still fails', () {
    expect(
      _lines(<String, String>{
        _kFile: _annotated('@lazySingleton', 'Foo'),
        _kConfig: _config(_registers('FooBar')),
      }),
      <int>[3],
    );
  });

  test('a file without injectable annotations is skipped', () {
    expect(
      _lines(<String, String>{
        _kFile: 'class Foo {}\n',
        _kConfig: _config(_registers('Bar')),
      }),
      isEmpty,
    );
    expect(_lines(<String, String>{_kFile: 'class Foo {}\n'}), isEmpty);
  });

  test('generated config files are never checked', () {
    expect(
      _lines(<String, String>{
        _kConfig: _config(_registers('Bar')),
        _kOther: _annotated('@lazySingleton', 'Gone'),
      }),
      isEmpty,
    );
  });

  test('annotated classes outside lib are not checked', () {
    expect(
      _lines(<String, String>{
        'packages/a/test/foo_test.dart': _annotated('@lazySingleton', 'Foo'),
      }),
      isEmpty,
    );
  });

  test('apps/* lib sources are checked against their own config', () {
    expect(
      _lines(<String, String>{
        _kAppFile: _annotated('@lazySingleton', 'Foo'),
        _kAppConfig: _config(_registers('Bar')),
      }),
      <int>[3],
    );
    expect(
      _lines(<String, String>{
        _kAppFile: _annotated('@lazySingleton', 'Foo'),
        _kAppConfig: _config(_registers('Foo')),
      }),
      isEmpty,
    );
  });

  group('configs read from disk', () {
    late Directory root;

    setUp(() {
      root = Directory.systemTemp.createTempSync('stale_codegen_');
    });

    tearDown(() {
      root.deleteSync(recursive: true);
    });

    void write(String rel, String text) {
      File(p.join(root.path, rel))
        ..createSync(recursive: true)
        ..writeAsStringSync(text);
    }

    Future<List<LintViolation>> lint(Map<String, String> targets) async {
      final LintEngine engine = LintEngine(<LintRule>[StaleCodegenRule()]);
      await engine.resolve(root.path, targets);
      return engine.run(targets);
    }

    test('a registration on disk absent from the sources is clean', () async {
      write(_kConfig, _config(_registers('Foo')));
      expect(
        await lint(<String, String>{
          _kFile: _annotated('@lazySingleton', 'Foo'),
        }),
        isEmpty,
      );
    });

    test('a *.module.dart on disk is read as the DI registry', () async {
      write(_kModule, _config(_registers('Foo')));
      expect(
        await lint(<String, String>{
          _kFile: _annotated('@lazySingleton', 'Foo'),
        }),
        isEmpty,
      );
    });

    test('a class missing from the config on disk is a violation', () async {
      write(_kConfig, _config(_registers('Bar')));
      final List<LintViolation> v = await lint(<String, String>{
        _kFile: _annotated('@lazySingleton', 'Foo'),
      });
      expect(v.map((LintViolation x) => x.line), <int>[3]);
      expect(v.single.message, contains('does not register it'));
    });

    test('reads the config directory and files through the injected '
        'HostFiles', () async {
      write(_kConfig, _config(_registers('Foo')));
      final _RecordingFiles files = _RecordingFiles();
      final LintEngine engine = LintEngine(<LintRule>[
        StaleCodegenRule(files: files),
      ]);
      final Map<String, String> targets = <String, String>{
        _kFile: _annotated('@lazySingleton', 'Foo'),
      };
      await engine.resolve(root.path, targets);
      expect(engine.run(targets), isEmpty);
      expect(files.paths, contains(p.join(root.path, 'packages/a/lib')));
      expect(files.paths, contains(p.join(root.path, _kConfig)));
    });

    test('a package with no config on disk is a violation', () async {
      final List<LintViolation> v = await lint(<String, String>{
        _kFile: _annotated('@lazySingleton', 'Foo'),
      });
      expect(v.single.message, contains('has no generated DI config'));
    });
  });
}
