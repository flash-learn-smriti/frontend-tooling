import 'dart:io';

import 'package:test/test.dart';
import 'package:ws_runner/ws_runner.dart';

void main() {
  test('readBlocSources reads packages/*/lib and apps/*/lib, skipping generated files, test/ and tool/', () {
    final root = Directory.systemTemp.createTempSync('bloc_sources_test');
    addTearDown(() => root.deleteSync(recursive: true));
    void write(String rel, String content) => File('${root.path}/$rel')
      ..createSync(recursive: true)
      ..writeAsStringSync(content);
    write('packages/foo/lib/a.dart', 'a');
    write('packages/foo/lib/src/deep.dart', 'd');
    write('packages/foo/lib/l10n/app_en.dart', 'l');
    write('apps/smriti/lib/main.dart', 'm');
    for (final ext in ['g', 'freezed', 'gr', 'config', 'mocks']) {
      write('packages/foo/lib/a.$ext.dart', 'x');
    }
    write('packages/foo/lib/notes.txt', 'x');
    write('packages/foo/test/a_test.dart', 'x');
    write('packages/foo/build/lib/b.dart', 'x');
    write('tool/ws_runner/lib/x.dart', 'x');

    expect(readBlocSources(root.path), {
      'packages/foo/lib/a.dart': 'a',
      'packages/foo/lib/src/deep.dart': 'd',
      'packages/foo/lib/l10n/app_en.dart': 'l',
      'apps/smriti/lib/main.dart': 'm',
    });
  });

  List<String> run(String src) => blocNameViolations({'a.dart': src});

  test('reports a concrete Cubit with no analyticsName as path:line and class name (A22)', () {
    expect(run('\nclass X extends Cubit<int> {}\n'), ['a.dart:2 X']);
  });

  test('reports a bloc whose analyticsName returns another name (A22)', () {
    expect(
      run('''
class X extends Bloc<int, int> implements AnalyticsNamed {
  String get analyticsName => 'Y';
}
'''),
      ['a.dart:1 X'],
    );
  });

  test('reports a class extending another workspace bloc class without its own name, and one declared across lines with a with clause (A22)', () {
    expect(
      run('''
abstract class B extends Cubit<int> implements AnalyticsNamed {}
class C extends B {}
class D
    extends Bloc<int, int>
    with HighFrequencyBloc {}
'''),
      ['a.dart:2 C', 'a.dart:3 D'],
    );
  });

  test('reports a class missing implements AnalyticsNamed even with the getter (A22)', () {
    expect(
      run('''
class X extends Cubit<int> {
  String get analyticsName => 'X';
}
'''),
      ['a.dart:1 X'],
    );
  });

  test('does not report an abstract class (A22)', () {
    expect(run('abstract class X extends Cubit<int> {}'), isEmpty);
  });

  test('passes a bloc with implements AnalyticsNamed and analyticsName returning its own class name (A22)', () {
    expect(
      run('''
abstract class V extends Cubit<int> implements AnalyticsNamed {}
class X extends Cubit<int> implements AnalyticsNamed {
  @override
  String get analyticsName => 'X';
}
class Y extends V {
  @override
  String get analyticsName { return "Y"; }
}
'''),
      isEmpty,
    );
  });
}
