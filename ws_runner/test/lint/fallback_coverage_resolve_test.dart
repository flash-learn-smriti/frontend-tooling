import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:test/test.dart';
import 'package:ws_runner/ws_runner.dart';

const String _kRule = 'smriti/fallback-coverage';
const String _kConfig = 'packages/foo/test/flutter_test_config.dart';
const String _kA = 'packages/foo/test/a_test.dart';

const String _kLib = '''
class FreezedEvent {
  const FreezedEvent.start();
}

class OtherEvent {}

class Bus {
  void add(FreezedEvent event) {}
  void other(OtherEvent event) {}
  void flag(bool b) {}
}

T any<T>() => throw UnimplementedError();

T captureAny<T>() => throw UnimplementedError();

void registerFallbackValue<T>(T value) {}
''';

const String _kConfigSource = '''
import '../lib/bus.dart';

void registerFallbacks() {
  registerFallbackValue(const FreezedEvent.start());
  registerFallbackValue(OtherEvent());
}
''';

String _test(String body) =>
    '''
import '../lib/bus.dart';

void main() {
  final Bus bus = Bus();
$body
}
''';

late Directory _root;
late Map<String, String> _workspace;

void _write(String rel, String content) {
  File(p.join(_root.path, rel))
    ..createSync(recursive: true)
    ..writeAsStringSync(content);
  _workspace[rel] = content;
}

void _delete(String rel) {
  File(p.join(_root.path, rel)).deleteSync();
  _workspace.remove(rel);
}

FallbackCoverageRule _rule() =>
    defaultLintRules().whereType<FallbackCoverageRule>().single;

List<String> _tests() => <String>[
  for (final String f in _workspace.keys)
    if (f.endsWith('_test.dart')) f,
];

Future<List<String>> _lint(List<String> files) async {
  final Map<String, String> targets = <String, String>{
    for (final String f in files) f: _workspace[f]!,
  };
  final LintEngine engine = LintEngine(<LintRule>[_rule()]);
  Map<String, String> pool() => _workspace;
  await engine.resolve(_root.path, targets, workspace: pool);
  return <String>[
    for (final LintViolation v in engine.run(targets, workspace: pool)) '$v',
  ];
}

void main() {
  setUp(() {
    _workspace = <String, String>{};
    _root = Directory.systemTemp.createTempSync('fallback_resolve_');
    _write('pubspec.yaml', 'name: root\nworkspace:\n  - packages/foo\n');
    _write('packages/foo/pubspec.yaml', 'name: foo\n');
    _write('packages/foo/lib/bus.dart', _kLib);
    _write(_kConfig, _kConfigSource);
    _write(_kA, _test('  bus.add(any());\n  bus.other(captureAny());'));
    _write('packages/foo/test/plain_test.dart', _test('  bus.flag(true);'));
    _write('packages/foo/test/bool_test.dart', _test('  bus.flag(any());'));
  });

  tearDown(() => _root.deleteSync(recursive: true));

  group('mayReport', () {
    final FallbackCoverageRule rule = _rule();

    test('a test file mentioning any or captureAny may report', () {
      expect(rule.mayReport(_kA, 'x(any())'), isTrue);
      expect(rule.mayReport(_kA, 'x(captureAny())'), isTrue);
    });

    test('a test file mentioning neither cannot report', () {
      expect(rule.mayReport(_kA, 'company(anything)'), isFalse);
    });

    test('a prefixed any is still a mention', () {
      expect(rule.mayReport(_kA, 'x(m.any())'), isTrue);
    });

    test('the package config may always report its dead registrations', () {
      expect(rule.mayReport(_kConfig, 'void main() {}'), isTrue);
    });
  });

  group('resolve scope', () {
    test('a test without any matcher reports nothing', () async {
      expect(
        await _lint(<String>['packages/foo/test/plain_test.dart']),
        isEmpty,
      );
    });

    test(
      'a registered type is clean checking one file or the package',
      () async {
        expect(await _lint(<String>[_kA]), isEmpty);
        expect(await _lint(_tests()), isEmpty);
      },
    );

    test('an unregistered type is reported alone as the package run reports '
        'it', () async {
      _write(_kConfig, 'void registerFallbacks() {}\n');
      final List<String> alone = await _lint(<String>[_kA]);
      final List<String> whole = await _lint(_tests());
      expect(alone, hasLength(2));
      expect(alone.every((String v) => v.contains(_kRule)), isTrue);
      expect(
        whole.where((String v) => v.contains('a_test.dart')).toList(),
        alone,
      );
    });

    test(
      'checking the config sees dead registrations across the package',
      () async {
        _delete(_kA);
        final List<String> v = await _lint(<String>[_kConfig]);
        expect(v, hasLength(2));
        expect(v.every((String m) => m.contains('warning')), isTrue);
      },
    );

    test('a test elsewhere in the package keeps a registration alive when '
        'only the config is checked', () async {
      expect(await _lint(<String>[_kConfig]), isEmpty);
    });

    test('the config checked with a test equals the package run', () async {
      _delete(_kA);
      expect(
        await _lint(<String>[_kConfig, 'packages/foo/test/bool_test.dart']),
        await _lint(<String>[_kConfig, ..._tests()]),
      );
    });
  });
}
