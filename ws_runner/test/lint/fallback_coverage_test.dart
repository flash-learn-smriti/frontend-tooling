import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:path/path.dart' as p;
import 'package:test/test.dart';
import 'package:ws_runner/ws_runner.dart';

const String _kFixtureLib = '''
import 'package:mocktail/mocktail.dart';

class FooEvent {}

class Ulid {}

class Failure {
  const Failure.unknown();
}

class Bus {
  void add(FooEvent event) {}
  void fail(Failure failure) {}
  void flag(bool b) {}
}

class MockBus extends Mock implements Bus {}
''';

late Directory _root;

String _write(String rel, String content) =>
    (File(p.join(_root.path, rel))
          ..createSync(recursive: true)
          ..writeAsStringSync(content))
        .path;

String _testFile(String body) =>
    '''
import 'package:fixture/bus.dart';
import 'package:mocktail/mocktail.dart';

void main() {
  final MockBus bus = MockBus();
$body
}
''';

String _config(String imports, String body) =>
    '''
$imports
import 'package:mocktail/mocktail.dart';

void registerFallbacks() {
$body
}
''';

int _lineOf(String content, String needle) =>
    content.split('\n').indexWhere((String l) => l.contains(needle)) + 1;

Future<FallbackCoverage> _check(List<String> files) =>
    checkFallbackCoverage(packageRoot: _root.path, testFiles: files);

class _RecordingHostFiles implements HostFiles {
  final List<String> paths = <String>[];

  @override
  File file(String path) {
    paths.add(path);
    return const IoHostFiles().file(path);
  }

  @override
  Directory directory(String path) {
    paths.add(path);
    return const IoHostFiles().directory(path);
  }
}

void main() {
  setUp(() async {
    _root = Directory.systemTemp.createTempSync('fallback_coverage_');
    final Uri mocktail = (await Isolate.resolvePackageUri(
      Uri.parse('package:mocktail/mocktail.dart'),
    ))!;
    _write('pubspec.yaml', 'name: fixture\nenvironment:\n  sdk: ^3.0.0\n');
    _write('lib/bus.dart', _kFixtureLib);
    _write(
      '.dart_tool/package_config.json',
      jsonEncode(<String, Object>{
        'configVersion': 2,
        'packages': <Map<String, String>>[
          <String, String>{
            'name': 'fixture',
            'rootUri': '../',
            'packageUri': 'lib/',
            'languageVersion': '3.0',
          },
          <String, String>{
            'name': 'mocktail',
            'rootUri': mocktail.resolve('../').toString(),
            'packageUri': 'lib/',
            'languageVersion': '3.0',
          },
        ],
      }),
    );
  });

  tearDown(() => _root.deleteSync(recursive: true));

  test(
    'an unregistered matched type is a violation with its location',
    () async {
      _write(
        'test/flutter_test_config.dart',
        _config(
          "import 'package:fixture/bus.dart';",
          '  registerFallbackValue(Ulid());\n'
              '  registerFallbackValue(const Failure.unknown());',
        ),
      );
      final String src = _testFile('''
  verifyNever(() => bus.add(any()));''');
      final String file = _write('test/bus_test.dart', src);

      final FallbackCoverage result = await _check(<String>[file]);

      expect(result.violations, hasLength(1));
      final FallbackViolation violation = result.violations.single;
      expect(violation.type, 'FooEvent');
      expect(violation.file, file);
      expect(violation.line, _lineOf(src, 'bus.add(any())'));
      expect(violation.registration, 'registerFallbackValue(<FooEvent value>)');
    },
  );

  test('a matched type that is registered is not a violation', () async {
    _write(
      'test/flutter_test_config.dart',
      _config(
        "import 'package:fixture/bus.dart';",
        '  registerFallbackValue(FooEvent());',
      ),
    );
    final String file = _write(
      'test/bus_test.dart',
      _testFile('''
  verifyNever(() => bus.add(any()));'''),
    );

    final FallbackCoverage result = await _check(<String>[file]);

    expect(result.violations, isEmpty);
    expect(result.dead, isEmpty);
  });

  test('the registration hint is a placeholder that names the type without '
      'assuming a default constructor', () async {
    final String file = _write(
      'test/bus_test.dart',
      _testFile('''
  verifyNever(() => bus.fail(any()));'''),
    );

    final FallbackCoverage result = await _check(<String>[file]);

    expect(
      result.violations.map((FallbackViolation v) => v.registration),
      <String>['registerFallbackValue(<Failure value>)'],
    );
  });

  test(
    'reads the registration config through the injected HostFiles',
    () async {
      final String config = _write(
        'test/flutter_test_config.dart',
        _config(
          "import 'package:fixture/bus.dart';",
          '  registerFallbackValue(FooEvent());',
        ),
      );
      final String file = _write(
        'test/bus_test.dart',
        _testFile('''
  verifyNever(() => bus.add(any()));'''),
      );
      final _RecordingHostFiles host = _RecordingHostFiles();

      final FallbackCoverage result = await checkFallbackCoverage(
        packageRoot: _root.path,
        testFiles: <String>[file],
        files: host,
      );

      expect(host.paths, contains(config));
      expect(result.violations, isEmpty);
    },
  );

  test('finds the Dart SDK through the injected HostFiles', () async {
    final String file = _write(
      'test/bus_test.dart',
      _testFile('''
  verifyNever(() => bus.add(any()));'''),
    );
    final _RecordingHostFiles host = _RecordingHostFiles();

    await checkFallbackCoverage(
      packageRoot: _root.path,
      testFiles: <String>[file],
      files: host,
    );

    expect(
      host.paths,
      contains(
        endsWith(
          p.join(
            'lib',
            '_internal',
            'sdk_library_metadata',
            'lib',
            'libraries.dart',
          ),
        ),
      ),
    );
  });

  test('a registered type that no matcher matches is reported as dead, not as '
      'a violation', () async {
    _write(
      'test/flutter_test_config.dart',
      _config(
        "import 'package:fixture/bus.dart';",
        '  registerFallbackValue(Ulid());',
      ),
    );
    final String file = _write(
      'test/bus_test.dart',
      _testFile('''
  verifyNever(() => bus.flag(any()));'''),
    );

    final FallbackCoverage result = await _check(<String>[file]);

    expect(result.violations, isEmpty);
    expect(result.dead, <String>['Ulid']);
  });

  test('without a flutter_test_config.dart every non-default matched type is a '
      'violation', () async {
    final String file = _write(
      'test/bus_test.dart',
      _testFile('''
  verifyNever(() => bus.add(any()));
  verifyNever(() => bus.flag(any()));'''),
    );

    final FallbackCoverage result = await _check(<String>[file]);

    expect(result.violations.map((FallbackViolation v) => v.type), <String>[
      'FooEvent',
    ]);
    expect(result.dead, isEmpty);
  });

  test('a registration through a prefixed import matches the type it '
      'registers', () async {
    _write(
      'test/flutter_test_config.dart',
      _config(
        "import 'package:fixture/bus.dart' as fx;",
        '  registerFallbackValue(fx.FooEvent());',
      ),
    );
    final String file = _write(
      'test/bus_test.dart',
      _testFile('''
  verifyNever(() => bus.add(any()));'''),
    );

    final FallbackCoverage result = await _check(<String>[file]);

    expect(result.violations, isEmpty);
    expect(result.dead, isEmpty);
  });

  group('mocktail lookup semantics', () {
    setUp(() {
      _write('lib/hierarchy.dart', _kHierarchyLib);
    });

    test(
      'a registered subclass covers a matched supertype parameter',
      () async {
        _write(
          'test/flutter_test_config.dart',
          _config(_kHierarchyImport, '  registerFallbackValue(Derived());'),
        );
        final String file = _write(
          'test/api_test.dart',
          _hierarchyTest('  verifyNever(() => api.take(any()));'),
        );

        final FallbackCoverage result = await _check(<String>[file]);

        expect(result.violations, isEmpty);
        expect(result.dead, isEmpty);
      },
    );

    test(
      'a registered supertype does not cover a matched subclass parameter',
      () async {
        _write(
          'test/flutter_test_config.dart',
          _config(_kHierarchyImport, '  registerFallbackValue(Base());'),
        );
        final String file = _write(
          'test/api_test.dart',
          _hierarchyTest('  verifyNever(() => api.exact(any()));'),
        );

        final FallbackCoverage result = await _check(<String>[file]);

        expect(result.violations.map((FallbackViolation v) => v.type), <String>[
          'Derived',
        ]);
        expect(result.dead, <String>['Base']);
      },
    );

    test('a generic parameter is covered by a registered subclass of its '
        'instantiation', () async {
      _write(
        'test/flutter_test_config.dart',
        _config(_kHierarchyImport, '  registerFallbackValue(OfflineDefs());'),
      );
      final String file = _write(
        'test/api_test.dart',
        _hierarchyTest('  verifyNever(() => api.define(any()));'),
      );

      final FallbackCoverage result = await _check(<String>[file]);

      expect(result.violations, isEmpty);
      expect(result.dead, isEmpty);
    });

    test('a generic parameter is covered by a registered subclass of the same '
        'parameterized type', () async {
      _write(
        'test/flutter_test_config.dart',
        _config(_kHierarchyImport, '  registerFallbackValue(Sub());'),
      );
      final String file = _write(
        'test/api_test.dart',
        _hierarchyTest('  verifyNever(() => api.hold(any()));'),
      );

      final FallbackCoverage result = await _check(<String>[file]);

      expect(result.violations, isEmpty);
      expect(result.dead, isEmpty);
    });

    test(
      'a None sentinel covers an Option parameter of any element type',
      () async {
        _write(
          'test/flutter_test_config.dart',
          _config(_kHierarchyImport, '  registerFallbackValue(const None());'),
        );
        final String file = _write(
          'test/api_test.dart',
          _hierarchyTest('  verifyNever(() => api.pick(any()));'),
        );

        final FallbackCoverage result = await _check(<String>[file]);

        expect(result.violations, isEmpty);
        expect(result.dead, isEmpty);
      },
    );

    test('a later registration that an earlier subclass shadows for every '
        'matched parameter is dead', () async {
      _write(
        'test/flutter_test_config.dart',
        _config(
          _kHierarchyImport,
          '  registerFallbackValue(Derived());\n'
          '  registerFallbackValue(Base());',
        ),
      );
      final String file = _write(
        'test/api_test.dart',
        _hierarchyTest('  verifyNever(() => api.take(any()));'),
      );

      final FallbackCoverage result = await _check(<String>[file]);

      expect(result.violations, isEmpty);
      expect(result.dead, <String>['Base']);
    });

    test('a collection registration is dead when the built-in empty list '
        'covers the parameter', () async {
      _write(
        'test/flutter_test_config.dart',
        _config(_kHierarchyImport, '  registerFallbackValue(<Base>[]);'),
      );
      final String file = _write(
        'test/api_test.dart',
        _hierarchyTest('  verifyNever(() => api.items(any()));'),
      );

      final FallbackCoverage result = await _check(<String>[file]);

      expect(result.violations, isEmpty);
      expect(result.dead, <String>['List<Base>']);
    });

    test('an Iterable parameter needs no registration because mocktail '
        'defaults cover it', () async {
      final String file = _write(
        'test/api_test.dart',
        _hierarchyTest('  verifyNever(() => api.items(any()));'),
      );

      final FallbackCoverage result = await _check(<String>[file]);

      expect(result.violations, isEmpty);
      expect(result.dead, isEmpty);
    });

    test('a Map registration is dead because the built-in empty map satisfies '
        'every map parameter', () async {
      _write(
        'test/flutter_test_config.dart',
        _config(
          _kHierarchyImport,
          '  registerFallbackValue(<String, Object>{});',
        ),
      );
      final String file = _write(
        'test/api_test.dart',
        _hierarchyTest('  verifyNever(() => api.table(any()));'),
      );

      final FallbackCoverage result = await _check(<String>[file]);

      expect(result.violations, isEmpty);
      expect(result.dead, <String>['Map<String, Object>']);
    });

    test('a nullable parameter is not looked up, so a registration only it '
        'could use is dead', () async {
      _write(
        'test/flutter_test_config.dart',
        _config(_kHierarchyImport, '  registerFallbackValue(Base());'),
      );
      final String file = _write(
        'test/api_test.dart',
        _hierarchyTest('  verifyNever(() => api.maybe(any()));'),
      );

      final FallbackCoverage result = await _check(<String>[file]);

      expect(result.violations, isEmpty);
      expect(result.dead, <String>['Base']);
    });

    test('a function parameter with named parameters is missing without a '
        'registration', () async {
      final String file = _write(
        'test/api_test.dart',
        _hierarchyTest('  verifyNever(() => api.callback(any()));'),
      );

      final FallbackCoverage result = await _check(<String>[file]);

      expect(result.violations.map((FallbackViolation v) => v.type), <String>[
        'void Function({int x})',
      ]);
    });

    test(
      "a function parameter within the arity of mocktail's built-in callback "
      'needs no registration',
      () async {
        final String file = _write(
          'test/api_test.dart',
          _hierarchyTest('  verifyNever(() => api.positional(any()));'),
        );

        final FallbackCoverage result = await _check(<String>[file]);

        expect(result.violations, isEmpty);
        expect(result.dead, isEmpty);
      },
    );

    test('a parameter with only a sibling registered stays missing', () async {
      _write(
        'test/flutter_test_config.dart',
        _config(_kHierarchyImport, '  registerFallbackValue(Other());'),
      );
      final String file = _write(
        'test/api_test.dart',
        _hierarchyTest('  verifyNever(() => api.exact(any()));'),
      );

      final FallbackCoverage result = await _check(<String>[file]);

      expect(result.violations.map((FallbackViolation v) => v.type), <String>[
        'Derived',
      ]);
      expect(result.dead, <String>['Other']);
    });
  });
}

const String _kHierarchyImport = "import 'package:fixture/hierarchy.dart';";

const String _kHierarchyLib = '''
import 'package:mocktail/mocktail.dart';

class Base {}

class Derived extends Base {}

class Other extends Base {}

class Defs<T> {}

class OfflineDefs extends Defs<bool> {}

class Holder<T> {}

class Sub extends Holder<Object?> {}

abstract class Option<T> {}

final class None extends Option<Never> {
  const None();
}

class Api {
  void take(Base b) {}
  void exact(Derived d) {}
  void define(Defs<Object?> d) {}
  void hold(Holder<Object?> h) {}
  void pick(Option<String> o) {}
  void items(Iterable<Base> i) {}
  void table(Map<String, int> m) {}
  void maybe(Base? b) {}
  void callback(void Function({int x}) f) {}
  void positional(void Function(int) f) {}
}
''';

String _hierarchyTest(String body) =>
    '''
$_kHierarchyImport
import 'package:mocktail/mocktail.dart';

void main() {
  final Api api = Api();
$body
}
''';
