import 'dart:convert';
import 'dart:io';

import 'package:agentctl/src/chain/domain/state_paths.dart';
import 'package:agentctl/src/core/di/chain_run_root.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/workspace/data/io_file_store.dart';
import 'package:agentctl/src/workspace/data/io_host_environment.dart';
import 'package:agentctl/src/workspace/data/io_lock_store.dart';
import 'package:agentctl/src/workspace/data/io_shell.dart';
import 'package:agentctl/src/workspace/data/system_clock.dart';
import 'package:agentctl/src/workspace/domain/locks.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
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
  late StatePaths paths;
  late String machine;
  late Workspace ws;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('agentctl_lock_');
    paths = StatePaths(p.join(dir.path, 'topic'), files: const IoFileStore())
      ..ensure();
    machine = p.join(dir.path, 'machine.lock');
    ws = Workspace(dir.path, const IoShell(), files: const IoFileStore());
  });
  tearDown(() => dir.deleteSync(recursive: true));

  Future<Object?> runChain() async {
    try {
      await runChainCommand(
        ws,
        'topic',
        1,
        paths: paths,
        machineLockPath: machine,
        host: const MapHostEnvironment({}),
      );
    } on GateError catch (e) {
      return e;
    }
    return null;
  }

  test('a second run against the same state dir fails while the first '
      'holds the lock', () async {
    final holder = await _Holder.start(paths.runLock);
    addTearDown(holder.stop);
    final error = await runChain();
    expect(
      error,
      isA<GateError>().having(
        (e) => e.message,
        'message',
        allOf(
          contains('another chain run holds ${paths.runLock}'),
          contains('(pid ${holder.pid})'),
        ),
      ),
    );
  });

  test('a run on another topic is refused by the machine lock', () async {
    final holder = await _Holder.start(machine);
    addTearDown(holder.stop);
    final error = await runChain();
    expect(
      error,
      isA<GateError>().having(
        (e) => e.message,
        'message',
        contains('another chain run holds $machine'),
      ),
    );
  });

  test('the OS frees the lock when its holder dies: no stale lock', () async {
    final holder = await _Holder.start(paths.runLock);
    holder.process.kill(ProcessSignal.sigkill);
    await holder.process.exitCode;
    final lock = RunLock.acquire(
      paths.runLock,
      locks: const IoLockStore(),
      clock: const SystemClock(),
    );
    addTearDown(lock.release);
    expect(File(paths.runLock).readAsStringSync(), contains('"pid":$pid'));
  });

  test('acquire records the pid and start time, release lets go', () {
    final lock = RunLock.acquire(
      paths.runLock,
      locks: const IoLockStore(),
      clock: const SystemClock(),
    );
    final info = jsonDecode(File(paths.runLock).readAsStringSync()) as Map;
    expect(info['pid'], pid);
    expect(DateTime.parse(info['started'] as String).isUtc, isTrue);
    lock.release();
    RunLock.acquire(
      paths.runLock,
      locks: const IoLockStore(),
      clock: const SystemClock(),
    ).release();
  });
}
