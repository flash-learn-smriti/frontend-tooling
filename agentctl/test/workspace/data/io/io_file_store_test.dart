import 'dart:io';

import 'package:agentctl/src/core/di/injection.dart';
import 'package:agentctl/src/core/failure.dart';
import 'package:agentctl/src/workspace/data/io/io_file_store.dart';
import 'package:agentctl/src/workspace/domain/file_store.dart';
import 'package:fpdart/fpdart.dart';
import 'package:get_it/get_it.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  late Directory dir;
  const IoFileStore store = IoFileStore();

  setUp(() => dir = Directory.systemTemp.createTempSync('agentctl_fs_'));
  tearDown(() => dir.deleteSync(recursive: true));

  test('write creates the parents and read returns the text (A1)', () {
    final String path = p.join(dir.path, 'a', 'b', 'f.txt');
    expect(store.write(path, 'héllo'), const Right<Failure, Unit>(unit));
    expect(File(path).readAsStringSync(), 'héllo');
    expect(store.read(path), const Right<Failure, String>('héllo'));
  });

  test('read of a missing path is Left(Failure.fileSystem) with the OS '
      'message and nothing throws (A1)', () {
    final String path = p.join(dir.path, 'missing.txt');
    final Failure? failure = store.read(path).getLeft().toNullable();
    expect(failure, isNotNull);
    final String reason = failure!.maybeMap(
      fileSystem: (FileSystemFailure f) {
        expect(f.path, path);
        return f.reason;
      },
      orElse: () => '',
    );
    expect(
      reason,
      contains(Platform.isWindows ? 'cannot find the file' : 'No such file'),
    );
  });

  test('readBytes returns the raw bytes of a file (A1)', () {
    final String path = p.join(dir.path, 'b.bin');
    File(path).writeAsBytesSync(<int>[0, 255, 10, 7]);
    expect(store.readBytes(path).getRight().toNullable(), <int>[0, 255, 10, 7]);
  });

  test('exists is true for a file, a directory and a symlink, false when '
      'missing (A4)', () {
    final String file = p.join(dir.path, 'f');
    File(file).writeAsStringSync('x');
    final String link = p.join(dir.path, 'l');
    Link(link).createSync(file);
    expect(store.exists(file), isTrue);
    expect(store.exists(dir.path), isTrue);
    expect(store.exists(link), isTrue);
    expect(store.exists(p.join(dir.path, 'nope')), isFalse);
  });

  test('read of a directory is a Left (A1)', () {
    final Failure? failure = store.read(dir.path).getLeft().toNullable();
    expect(
      failure,
      isA<FileSystemFailure>().having(
        (FileSystemFailure f) => f.path,
        'path',
        dir.path,
      ),
    );
  });

  test('read of bytes that are not UTF-8 is a Left naming the path, not a '
      'throw (A1)', () {
    final String path = p.join(dir.path, 'bad.txt');
    File(path).writeAsBytesSync(<int>[0x41, 0xff, 0xfe]);
    final Failure? failure = store.read(path).getLeft().toNullable();
    expect(
      failure,
      isA<FileSystemFailure>()
          .having((FileSystemFailure f) => f.path, 'path', path)
          .having(
            (FileSystemFailure f) => f.reason,
            'reason',
            contains('utf-8'),
          ),
    );
  });

  test('readBytes of a missing path is a Left naming that path (A1)', () {
    final String path = p.join(dir.path, 'missing.bin');
    final Failure? failure = store.readBytes(path).getLeft().toNullable();
    expect(
      failure,
      isA<FileSystemFailure>()
          .having((FileSystemFailure f) => f.path, 'path', path)
          .having(
            (FileSystemFailure f) => f.reason,
            'reason',
            contains(Platform.isWindows ? 'cannot find' : 'No such file'),
          ),
    );
  });

  test('the container resolves FileStore to an IoFileStore (A16)', () {
    final GetIt getIt = configureDependencies(GetIt.asNewInstance());
    expect(getIt<FileStore>(), equals(const IoFileStore()));
  });
}
