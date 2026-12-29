import 'dart:io';

import 'package:agentctl/src/core/failure.dart';
import 'package:agentctl/src/workspace/data/io/io_file_store.dart';
import 'package:fpdart/fpdart.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  late Directory dir;
  const IoFileStore store = IoFileStore();

  setUp(() => dir = Directory.systemTemp.createTempSync('agentctl_fsm_'));
  tearDown(() => dir.deleteSync(recursive: true));

  test('rename moves a file and replaces an existing target (A4)', () {
    final String from = p.join(dir.path, 'from.txt');
    final String to = p.join(dir.path, 'to.txt');
    File(from).writeAsStringSync('new');
    File(to).writeAsStringSync('old');
    expect(store.rename(from, to), const Right<Failure, Unit>(unit));
    expect(File(from).existsSync(), isFalse);
    expect(File(to).readAsStringSync(), 'new');
  });

  test('rename of a missing source is a Left (A4)', () {
    final String missing = p.join(dir.path, 'nope');
    final String to = p.join(dir.path, 'to.txt');
    expect(
      store.rename(missing, to).fold((Failure f) => f, (_) => null),
      isA<FileSystemFailure>().having(
        (FileSystemFailure f) => f.path,
        'path',
        missing,
      ),
    );
    expect(File(to).existsSync(), isFalse);
  });

  test("copy copies the bytes and creates the target's parents (A4)", () {
    final String from = p.join(dir.path, 'from.bin');
    final String to = p.join(dir.path, 'a', 'b', 'to.bin');
    File(from).writeAsBytesSync(<int>[0, 1, 2, 255]);
    expect(store.copy(from, to), const Right<Failure, Unit>(unit));
    expect(File(to).readAsBytesSync(), <int>[0, 1, 2, 255]);
    expect(File(from).readAsBytesSync(), <int>[0, 1, 2, 255]);
  });

  test('copy of a missing source is a Left (A4)', () {
    final String missing = p.join(dir.path, 'nope');
    final String to = p.join(dir.path, 'out', 'to.txt');
    expect(
      store.copy(missing, to).fold((Failure f) => f, (_) => null),
      isA<FileSystemFailure>().having(
        (FileSystemFailure f) => f.path,
        'path',
        missing,
      ),
    );
    expect(File(to).existsSync(), isFalse);
  });

  test('link over an existing path is a Left naming that path and leaves the '
      'existing file untouched (A4)', () {
    final String target = p.join(dir.path, 'target.txt');
    final String taken = p.join(dir.path, 'taken.txt');
    File(target).writeAsStringSync('t');
    File(taken).writeAsStringSync('keep');
    expect(
      store.link(target, taken).fold((Failure f) => f, (_) => null),
      isA<FileSystemFailure>()
          .having((FileSystemFailure f) => f.path, 'path', taken)
          .having(
            (FileSystemFailure f) => f.reason,
            'reason',
            contains(Platform.isWindows ? 'exists' : 'File exists'),
          ),
    );
    expect(File(taken).readAsStringSync(), 'keep');
    expect(
      FileSystemEntity.typeSync(taken, followLinks: false),
      FileSystemEntityType.file,
    );
  });

  test('resolveLinks follows a symlink to its target and is a Left for a '
      'missing path (A4)', () {
    final String target = p.join(dir.path, 'target.txt');
    final String link = p.join(dir.path, 'ln');
    File(target).writeAsStringSync('x');
    Link(link).createSync(target);
    final String expected = File(target).resolveSymbolicLinksSync();
    expect(store.resolveLinks(link).getOrElse((_) => ''), expected);
    final String missing = p.join(dir.path, 'nope');
    expect(
      store.resolveLinks(missing).fold((Failure f) => f, (_) => null),
      isA<FileSystemFailure>().having(
        (FileSystemFailure f) => f.path,
        'path',
        missing,
      ),
    );
  });

  test('createTemp makes an empty directory under the system temp dir whose '
      'name starts with the prefix (A4)', () {
    final String made = store
        .createTemp('agentctl_fsm_tmp_')
        .getOrElse((_) => '');
    addTearDown(() {
      if (made.isNotEmpty && Directory(made).existsSync()) {
        Directory(made).deleteSync(recursive: true);
      }
    });
    expect(made, isNotEmpty);
    expect(Directory(made).existsSync(), isTrue);
    expect(Directory(made).listSync(), isEmpty);
    expect(p.basename(made), startsWith('agentctl_fsm_tmp_'));
    expect(p.equals(p.dirname(made), Directory.systemTemp.path), isTrue);
  });
}
