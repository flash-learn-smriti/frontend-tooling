import 'package:test/test.dart';
import 'package:ws_runner/ws_runner.dart';

void main() {
  test('memberDir finds the workspace member', () {
    expect(memberDir('packages/core/lib/a.dart'), 'packages/core');
    expect(memberDir('tool/ws_runner/test/a.dart'), 'tool/ws_runner');
    expect(memberDir('docs/a.md'), isNull);
  });

  test('resolveUri resolves relative and package uris, not dart: ones', () {
    const Map<String, String> dirs = <String, String>{'core': 'packages/core'};
    expect(
      resolveUri('packages/a/lib/src/x.dart', '../y.dart'),
      'packages/a/lib/y.dart',
    );
    expect(
      resolveUri('x.dart', 'package:core/src/c.dart', packageDirs: dirs),
      'packages/core/lib/src/c.dart',
    );
    expect(
      resolveUri('x.dart', 'package:other/o.dart', packageDirs: dirs),
      isNull,
    );
    expect(resolveUri('x.dart', 'dart:io'), isNull);
  });

  test('packageDirsOf maps pubspec members by directory name', () {
    expect(
      packageDirsOf(<String, String>{
        'packages/core/pubspec.yaml': '',
        'packages/core/lib/a.dart': '',
      }),
      <String, String>{'core': 'packages/core'},
    );
  });
}
