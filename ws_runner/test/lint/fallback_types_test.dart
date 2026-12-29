import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:path/path.dart' as p;
import 'package:test/test.dart';
import 'package:ws_runner/ws_runner.dart';

const String _kFixtureLib = '''
import 'package:mocktail/mocktail.dart';

class FooEvent {}

class Result<T> {}

class Bus {
  void add(FooEvent event) {}
  void send({required FooEvent x}) {}
  void maybe(FooEvent? event) {}
  void flag(bool b) {}
  void count(int n) {}
  void ratio(num n) {}
  void text(String s) {}
  void object(Object o) {}
  void items(List<FooEvent> l) {}
  void table(Map<String, int> m) {}
  void tags(Set<FooEvent> s) {}
  void when(DateTime d) {}
  void callback(void Function() f) {}
  void wrap(Result<FooEvent> r) {}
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

int _lineOf(String content, String needle) =>
    content.split('\n').indexWhere((String l) => l.contains(needle)) + 1;

Future<List<MatcherFallbackType>> _scan(List<String> files) =>
    matcherFallbackTypes(packageRoot: _root.path, testFiles: files);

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
    _root = Directory.systemTemp.createTempSync('fallback_types_');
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

  test('reads its test files through the injected HostFiles', () async {
    final String src = _testFile('''
  verifyNever(() => bus.add(any()));''');
    final String file = _write('test/bus_test.dart', src);
    final _RecordingHostFiles host = _RecordingHostFiles();

    final List<MatcherFallbackType> found = await matcherFallbackTypes(
      packageRoot: _root.path,
      testFiles: <String>[file],
      files: host,
    );

    expect(host.paths, contains(file));
    expect(found, <(String, String, int)>[
      ('FooEvent', file, _lineOf(src, 'bus.add(any())')),
    ]);
  });

  test('finds the Dart SDK through the injected HostFiles', () async {
    final String file = _write(
      'test/bus_test.dart',
      _testFile('''
  verifyNever(() => bus.add(any()));'''),
    );
    final _RecordingHostFiles host = _RecordingHostFiles();

    await matcherFallbackTypes(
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

  test('a non-nullable type matched by any() is reported with its file and '
      'line', () async {
    final String src = _testFile('''
  verifyNever(() => bus.add(any()));''');
    final String file = _write('test/bus_test.dart', src);

    final List<MatcherFallbackType> found = await _scan(<String>[file]);

    expect(found, <(String, String, int)>[
      ('FooEvent', file, _lineOf(src, 'bus.add(any())')),
    ]);
  });

  test('a named captureAny() on a typed named parameter reports the parameter '
      'type', () async {
    final String src = _testFile('''
  verify(() => bus.send(x: captureAny(named: 'x')));''');
    final String file = _write('test/named_test.dart', src);

    final List<MatcherFallbackType> found = await _scan(<String>[file]);

    expect(found, <(String, String, int)>[
      ('FooEvent', file, _lineOf(src, "captureAny(named: 'x')")),
    ]);
  });

  test('a matcher matched to a nullable parameter is not reported', () async {
    final String file = _write(
      'test/nullable_test.dart',
      _testFile('''
  verifyNever(() => bus.maybe(any()));'''),
    );

    expect(await _scan(<String>[file]), isEmpty);
  });

  test('matchers of types mocktail pre-registers are not reported', () async {
    final String file = _write(
      'test/defaults_test.dart',
      _testFile('''
  verifyNever(() => bus.flag(any()));
  verifyNever(() => bus.count(any()));
  verifyNever(() => bus.ratio(any()));
  verifyNever(() => bus.text(any()));
  verifyNever(() => bus.object(any()));
  verifyNever(() => bus.items(any()));
  verifyNever(() => bus.table(any()));
  verifyNever(() => bus.tags(any()));
  verifyNever(() => bus.when(any()));
  verifyNever(() => bus.callback(any()));'''),
    );

    expect(await _scan(<String>[file]), isEmpty);
  });

  test('a generic non-collection type matched by any() is reported with its '
      'type arguments', () async {
    final String src = _testFile('''
  verifyNever(() => bus.wrap(any()));''');
    final String file = _write('test/generic_test.dart', src);

    final List<MatcherFallbackType> found = await _scan(<String>[file]);

    expect(found, <(String, String, int)>[
      ('Result<FooEvent>', file, _lineOf(src, 'bus.wrap(any())')),
    ]);
  });

  test('a file with no matchers returns an empty list', () async {
    final String file = _write(
      'test/plain_test.dart',
      _testFile('''
  final int two = 1 + 1;'''),
    );

    expect(await _scan(<String>[file]), isEmpty);
  });

  test('only the given test files are scanned and every given file is '
      'reported', () async {
    final String srcA = _testFile('''
  verifyNever(() => bus.add(any()));''');
    final String srcB = _testFile('''
  verifyNever(() => bus.wrap(any()));''');
    final String a = _write('test/a_test.dart', srcA);
    final String b = _write('test/b_test.dart', srcB);
    _write(
      'test/not_passed_test.dart',
      _testFile('''
  verifyNever(() => bus.add(any()));'''),
    );

    final List<MatcherFallbackType> found = await _scan(<String>[a, b]);

    expect(
      found,
      equals(<(String, String, int)>[
        ('FooEvent', a, _lineOf(srcA, 'bus.add(any())')),
        ('Result<FooEvent>', b, _lineOf(srcB, 'bus.wrap(any())')),
      ]),
    );
  });
}
