import 'package:test/test.dart';
import 'package:ws_runner/ws_runner.dart';

import '../support/fixture_host.dart';

void main() {
  setUpAll(kFixtureHost.applyLayout);
  test('memberDir finds the workspace member', () {
    expect(memberDir('packages/core/lib/a.dart'), 'packages/core');
    expect(memberDir('tool/ws_runner/test/a.dart'), 'tool/ws_runner');
    expect(memberDir('docs/a.md'), isNull);
    expect(memberDir('apps/smriti/x'), 'apps/smriti');
    expect(memberDir('packages/core'), isNull);
    expect(memberDir('packages//x'), isNull);
    expect(memberDir('packages/'), isNull);
    expect(memberDir('xpackages/core/a'), isNull);
    expect(memberDir('tool/a/b/c.dart'), 'tool/a');
  });

  test('isPubspecPath matches only files named pubspec.yaml', () {
    expect(isPubspecPath('pubspec.yaml'), isTrue);
    expect(isPubspecPath('packages/a/pubspec.yaml'), isTrue);
    expect(isPubspecPath('packages/a/xpubspec.yaml'), isFalse);
    expect(isPubspecPath('packages/a/pubspec.yaml.bak'), isFalse);
    expect(isPubspecPath('xpubspec.yaml'), isFalse);
  });

  test('packageDirs helpers ignore non-members and nested pubspecs', () {
    expect(
      packageDirsByConvention(<String>['docs/a.md', 'apps/smriti/lib/a.dart']),
      <String, String>{'smriti': 'apps/smriti'},
    );
    expect(
      packageDirsOf(<String, String>{
        'pubspec.yaml': '',
        'packages/a/xpubspec.yaml': '',
        'apps/b/pubspec.yaml': '',
      }),
      <String, String>{'b': 'apps/b'},
    );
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

  test(
    'resolveUri normalises dot segments, doubled slashes and no-dir paths',
    () {
      const String from = 'packages/a/lib/src/x.dart';
      expect(resolveUri(from, 'y.dart'), 'packages/a/lib/src/y.dart');
      expect(resolveUri(from, './y.dart'), 'packages/a/lib/src/y.dart');
      expect(resolveUri(from, 'sub/../y.dart'), 'packages/a/lib/src/y.dart');
      expect(resolveUri(from, 'sub//y.dart'), 'packages/a/lib/src/sub/y.dart');
      expect(
        resolveUri(from, '../../../b/lib/y.dart'),
        'packages/b/lib/y.dart',
      );
      expect(resolveUri(from, '/abs/y.dart'), '/abs/y.dart');
      expect(resolveUri('x.dart', 'y/z.dart'), 'y/z.dart');
      expect(resolveUri('x.dart', '../z.dart'), '../z.dart');
      expect(resolveUri('./x.dart', 'z.dart'), 'z.dart');
      expect(resolveUri('a//b/x.dart', 'z.dart'), 'a/b/z.dart');
    },
  );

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
