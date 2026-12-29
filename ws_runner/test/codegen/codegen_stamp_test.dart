import 'dart:io';

import 'package:test/test.dart';
import 'package:ws_runner/src/codegen/codegen_stamp.dart';
import 'package:ws_runner/src/workspace/host_files.dart';
import 'package:ws_runner/src/workspace/workspace_member.dart';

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

const String _kEmptySha =
    'e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855';

WorkspaceMember _member({
  String name = 'a',
  String dir = 'packages/a',
  bool hasBuildRunner = true,
}) => WorkspaceMember(
  name: name,
  dir: dir,
  isFlutter: false,
  hasTests: false,
  hasBuildRunner: hasBuildRunner,
  hasL10n: false,
  workspaceDeps: const <String>{},
);

void main() {
  group('codegenStamp', () {
    late Directory root;

    setUp(() {
      root = Directory.systemTemp.createTempSync('codegen_stamp');
    });

    tearDown(() {
      root.deleteSync(recursive: true);
    });

    void write(String rel, String content) {
      final File f = File('${root.path}/$rel');
      f.parent.createSync(recursive: true);
      f.writeAsStringSync(content);
    }

    void remove(String rel) => File('${root.path}/$rel').deleteSync();

    String stamp([List<WorkspaceMember>? members]) =>
        codegenStamp(root.path, members ?? <WorkspaceMember>[_member()], 'env');

    test('is the SHA-256 of the empty input when nothing exists', () {
      expect(stamp(), equals(_kEmptySha));
    });

    test('hashes the sorted path, NUL, and content hash of every input', () {
      write('packages/a/lib/x.dart', 'A\n');
      write('packages/a/pubspec.yaml', 'P\n');
      write('pubspec.lock', 'L\n');

      expect(
        stamp(),
        equals(
          '4c095c62014a340655bee7182cd09df4b9d41877f9debe699a8bdc47848c514d',
        ),
      );
    });

    test('reads every input through the injected HostFiles', () {
      write('packages/a/lib/x.dart', 'A\n');
      write('pubspec.lock', 'L\n');
      final _RecordingHostFiles recorder = _RecordingHostFiles();

      final String viaRecorder = codegenStamp(
        root.path,
        <WorkspaceMember>[_member()],
        'env',
        hostFiles: recorder,
      );

      expect(viaRecorder, equals(stamp()));
      expect(recorder.paths, contains('${root.path}/pubspec.lock'));
      expect(recorder.paths, contains('${root.path}/packages/a/lib'));
      expect(recorder.paths, contains('${root.path}/packages/a/lib/x.dart'));
    });

    test('does not depend on the order of the members', () {
      write('packages/a/lib/x.dart', 'A\n');
      write('packages/b/lib/y.dart', 'B\n');
      final WorkspaceMember a = _member();
      final WorkspaceMember b = _member(name: 'b', dir: 'packages/b');

      expect(
        stamp(<WorkspaceMember>[a, b]),
        equals(stamp(<WorkspaceMember>[b, a])),
      );
    });

    test('changes when the content of an input changes and reverts', () {
      write('packages/a/lib/x.dart', 'A\n');
      final String before = stamp();

      write('packages/a/lib/x.dart', 'A2\n');
      expect(stamp(), isNot(equals(before)));

      write('packages/a/lib/x.dart', 'A\n');
      expect(stamp(), equals(before));
    });

    test('changes when an input is renamed even with the same content', () {
      write('packages/a/lib/x.dart', 'A\n');
      final String before = stamp();

      remove('packages/a/lib/x.dart');
      write('packages/a/lib/y.dart', 'A\n');

      expect(stamp(), isNot(equals(before)));
    });

    test('reads nested files under lib recursively', () {
      write('packages/a/lib/src/deep/z.dart', 'Z\n');
      final String before = stamp();

      write('packages/a/lib/src/deep/z.dart', 'Z2\n');

      expect(stamp(), isNot(equals(before)));
    });

    test('ignores members that do not run build_runner', () {
      write('packages/a/lib/x.dart', 'A\n');
      write('packages/c/lib/c.dart', 'C\n');
      final WorkspaceMember a = _member();
      final WorkspaceMember c = _member(
        name: 'c',
        dir: 'packages/c',
        hasBuildRunner: false,
      );
      final String withoutC = stamp(<WorkspaceMember>[a]);

      expect(stamp(<WorkspaceMember>[a, c]), equals(withoutC));
    });

    test('reads only build.yaml and pubspec.yaml outside lib', () {
      write('packages/a/lib/x.dart', 'A\n');
      final String before = stamp();

      write('packages/a/analysis_options.yaml', 'x: 1\n');
      expect(stamp(), equals(before));

      write('packages/a/build.yaml', 'targets: {}\n');
      expect(stamp(), isNot(equals(before)));
    });

    test('changes when the root pubspec.lock changes', () {
      write('packages/a/lib/x.dart', 'A\n');
      write('pubspec.lock', 'L\n');
      final String before = stamp();

      write('pubspec.lock', 'L2\n');

      expect(stamp(), isNot(equals(before)));
    });

    test('a member without lib contributes only its pubspec.yaml', () {
      write('packages/a/pubspec.yaml', 'P\n');

      expect(
        stamp(),
        equals(
          'c5bfc6eddc8ca4339024b345a09eba5b93057c8ef4bb3dcc9106c45f4d06a8e3',
        ),
      );
    });
  });
}
