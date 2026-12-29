import 'dart:convert';
import 'dart:io';

import 'package:agentctl/src/core/di/injection.dart';
import 'package:agentctl/src/core/failure.dart';
import 'package:agentctl/src/workspace/data/io/io_lock_store.dart';
import 'package:agentctl/src/workspace/domain/entities/lock_record.dart';
import 'package:agentctl/src/workspace/domain/lock_store.dart';
import 'package:fpdart/fpdart.dart';
import 'package:get_it/get_it.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

/// ponytail: Holds the lock from a second process, since fcntl locks do not
/// conflict inside one process.
class _Holder {
  _Holder(this.process, this.pid);

  final Process process;
  // ponytail: Windows' dart.exe runs the VM in a child, so Process.pid is the
  // launcher's pid, not the one the holder records; the holder reports its own.
  final int pid;

  static Future<_Holder> start(String path) async {
    final Process process = await Process.start(
      Platform.resolvedExecutable,
      <String>['test/_hold_lock.dart', path],
    );
    final String line = await process.stdout
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .first
        .timeout(const Duration(seconds: 60));
    expect(line, startsWith('locked '));
    return _Holder(process, int.parse(line.substring('locked '.length)));
  }

  Future<void> stop() async {
    await process.stdin.close();
    await process.exitCode;
  }
}

void main() {
  late Directory dir;
  late String path;
  final LockRecord record = LockRecord(
    pid: 4242,
    started: DateTime.utc(2026, 1, 2, 3, 4, 5),
  );

  setUp(() {
    dir = Directory.systemTemp.createTempSync('agentctl_lock_store_');
    path = p.join(dir.path, 'state', 'run.lock');
  });
  tearDown(() => dir.deleteSync(recursive: true));

  HeldLock held(Either<Failure, HeldLock> result) => result.fold(
    (Failure failure) => fail('expected Right, got $failure'),
    (HeldLock lock) => lock,
  );

  test('LockRecord.toJson encodes pid then started as UTC ISO (A6)', () {
    expect(
      jsonEncode(record.toJson()),
      '{"pid":4242,"started":"2026-01-02T03:04:05.000Z"}',
    );
    final LockRecord local = LockRecord(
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
    final HeldLock lock = held(const IoLockStore().acquire(path, record));
    addTearDown(lock.release);
    expect(lock.path, path);
    expect(
      File(path).readAsStringSync(),
      '{"pid":4242,"started":"2026-01-02T03:04:05.000Z"}',
    );
  });

  test('acquire while another run holds the file is Left(gate) naming path and pid (A9)', () async {
    Directory(p.dirname(path)).createSync(recursive: true);
    final _Holder holder = await _Holder.start(path);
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
    final _Holder holder = await _Holder.start(path);
    addTearDown(holder.stop);
    File(path).writeAsStringSync('not json');
    expect(
      const IoLockStore().acquire(path, record),
      Either<Failure, HeldLock>.left(
        Failure.gate('another chain run holds $path (pid unknown)'),
      ),
    );
  });

  test('after release another acquire in a subprocess succeeds (A9)', () async {
    held(const IoLockStore().acquire(path, record)).release();
    final _Holder holder = await _Holder.start(path);
    addTearDown(holder.stop);
    final Map<String, Object?> info =
        jsonDecode(File(path).readAsStringSync()) as Map<String, Object?>;
    expect(info['pid'], holder.pid);
  });

  test("release keeps the holder's last record on disk (D9)", () {
    held(const IoLockStore().acquire(path, record)).release();
    expect(
      File(path).readAsStringSync(),
      '{"pid":4242,"started":"2026-01-02T03:04:05.000Z"}',
    );
  });

  test('the container resolves LockStore to an IoLockStore (A16)', () {
    final GetIt getIt = configureDependencies(GetIt.asNewInstance());
    expect(getIt<LockStore>().runtimeType, equals(IoLockStore));
  });
}
