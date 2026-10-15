import 'dart:convert';
import 'dart:io';

import 'package:agentctl/src/core/di/injection.dart';
import 'package:agentctl/src/core/failure.dart';
import 'package:agentctl/src/workspace/data/io_lock_store.dart';
import 'package:agentctl/src/workspace/domain/entities/lock_record.dart';
import 'package:agentctl/src/workspace/domain/lock_store.dart';
import 'package:fpdart/fpdart.dart';
import 'package:get_it/get_it.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

/// A second process holding the OS lock on [path]: fcntl locks do not conflict
/// inside one process.
class _Holder {
  _Holder(this.process);

  final Process process;

  static Future<_Holder> start(String path) async {
    final process = await Process.start(Platform.resolvedExecutable, [
      'test/_hold_lock.dart',
      path,
    ]);
    final line = await process.stdout
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .first
        .timeout(const Duration(seconds: 60));
    expect(line, 'locked');
    return _Holder(process);
  }

  int get pid => process.pid;

  Future<void> stop() async {
    await process.stdin.close();
    await process.exitCode;
  }
}

void main() {
  late Directory dir;
  late String path;
  final record = LockRecord(
    pid: 4242,
    started: DateTime.utc(2026, 1, 2, 3, 4, 5),
  );

  setUp(() {
    dir = Directory.systemTemp.createTempSync('agentctl_lock_store_');
    path = p.join(dir.path, 'state', 'run.lock');
  });
  tearDown(() => dir.deleteSync(recursive: true));

  HeldLock held(Either<Failure, HeldLock> result) => result.fold(
    (failure) => fail('expected Right, got $failure'),
    (lock) => lock,
  );

  test('LockRecord.toJson encodes pid then started as UTC ISO (A6)', () {
    expect(
      jsonEncode(record.toJson()),
      '{"pid":4242,"started":"2026-01-02T03:04:05.000Z"}',
    );
    final local = LockRecord(
      pid: 7,
      started: DateTime.utc(2026, 1, 2).toLocal(),
    );
    expect(
      jsonEncode(local.toJson()),
      '{"pid":7,"started":"2026-01-02T00:00:00.000Z"}',
    );
  });

  test('acquire creates the parents and writes the record compact with no '
      'newline (A9)', () {
    expect(Directory(p.dirname(path)).existsSync(), isFalse);
    final lock = held(const IoLockStore().acquire(path, record));
    addTearDown(lock.release);
    expect(lock.path, path);
    expect(
      File(path).readAsStringSync(),
      '{"pid":4242,"started":"2026-01-02T03:04:05.000Z"}',
    );
  });

  test('acquire while another process holds the file is Left(Failure.gate) '
      'naming the path and the holder\'s pid (A9)', () async {
    Directory(p.dirname(path)).createSync(recursive: true);
    final holder = await _Holder.start(path);
    addTearDown(holder.stop);
    expect(
      const IoLockStore().acquire(path, record),
      Either<Failure, HeldLock>.left(
        Failure.gate('another chain run holds $path (pid ${holder.pid})'),
      ),
    );
  });

  test('acquire of a file whose content is not JSON reports pid unknown '
      'when held (A9)', () async {
    Directory(p.dirname(path)).createSync(recursive: true);
    final holder = await _Holder.start(path);
    addTearDown(holder.stop);
    // Advisory locks do not stop writes: replace the holder's record.
    File(path).writeAsStringSync('not json');
    expect(
      const IoLockStore().acquire(path, record),
      Either<Failure, HeldLock>.left(
        Failure.gate('another chain run holds $path (pid unknown)'),
      ),
    );
  });

  test('after release another acquire in a subprocess succeeds (A9)', () async {
    final lock = held(const IoLockStore().acquire(path, record));
    lock.release();
    final holder = await _Holder.start(path);
    addTearDown(holder.stop);
    final info = jsonDecode(File(path).readAsStringSync()) as Map;
    expect(info['pid'], holder.pid);
  });

  test('release keeps the holder\'s last record on disk (D9)', () {
    final lock = held(const IoLockStore().acquire(path, record));
    lock.release();
    expect(
      File(path).readAsStringSync(),
      '{"pid":4242,"started":"2026-01-02T03:04:05.000Z"}',
    );
  });

  test('the container resolves LockStore to an IoLockStore (A16)', () {
    final getIt = configureDependencies(GetIt.asNewInstance());
    expect(getIt<LockStore>(), isA<IoLockStore>());
  });
}
