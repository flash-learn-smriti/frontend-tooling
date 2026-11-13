import 'dart:io';

import 'package:agentctl/src/core/di/injection.dart';
import 'package:agentctl/src/core/failure.dart';
import 'package:agentctl/src/workspace/data/io_file_store.dart';
import 'package:agentctl/src/workspace/domain/file_store.dart';
import 'package:fpdart/fpdart.dart';
import 'package:get_it/get_it.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  late Directory dir;
  const store = IoFileStore();

  setUp(() => dir = Directory.systemTemp.createTempSync('agentctl_fs_'));
  tearDown(() => dir.deleteSync(recursive: true));

  test('write creates the parents and read returns the text (A1)', () {
    final path = p.join(dir.path, 'a', 'b', 'f.txt');
    expect(store.write(path, 'héllo'), const Right<Failure, Unit>(unit));
    expect(File(path).readAsStringSync(), 'héllo');
    expect(store.read(path), const Right<Failure, String>('héllo'));
  });

  test('read of a missing path is Left(Failure.fileSystem) with the OS '
      'message and nothing throws (A1)', () {
    final path = p.join(dir.path, 'missing.txt');
    final failure = store.read(path).getLeft().toNullable();
    expect(failure, isNotNull);
    final reason = failure!.maybeMap(
      fileSystem: (f) {
        expect(f.path, path);
        return f.reason;
      },
      orElse: () => '',
    );
    expect(reason, contains('No such file'));
  });

  test('readBytes returns the raw bytes of a file (A1)', () {
    final path = p.join(dir.path, 'b.bin');
    File(path).writeAsBytesSync([0, 255, 10, 7]);
    expect(store.readBytes(path).getRight().toNullable(), [0, 255, 10, 7]);
  });

  test('exists is true for a file, a directory and a symlink, false when '
      'missing (A4)', () {
    final file = p.join(dir.path, 'f');
    File(file).writeAsStringSync('x');
    final link = p.join(dir.path, 'l');
    Link(link).createSync(file);
    expect(store.exists(file), isTrue);
    expect(store.exists(dir.path), isTrue);
    expect(store.exists(link), isTrue);
    expect(store.exists(p.join(dir.path, 'nope')), isFalse);
  });

  test('read of a directory is a Left (A1)', () {
    expect(store.read(dir.path).isLeft(), isTrue);
  });

  test('the container resolves FileStore to an IoFileStore (A16)', () {
    final getIt = configureDependencies(GetIt.asNewInstance());
    expect(getIt<FileStore>(), isA<IoFileStore>());
  });
}
