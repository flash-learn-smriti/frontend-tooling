import 'dart:convert';
import 'dart:io';

import 'package:agentctl/src/chain/domain/entities/agentctl_config.dart';
import 'package:agentctl/src/chain/domain/ledger.dart';
import 'package:agentctl/src/feature/domain/tracking.dart';
import 'package:agentctl/src/gates/domain/deps.dart';
import 'package:agentctl/src/github/domain/entities/board_config.dart';
import 'package:agentctl/src/plan/domain/spec.dart';
import 'package:agentctl/src/workspace/data/io/io_file_store.dart';
import 'package:agentctl/src/workspace/data/io/io_lock_store.dart';
import 'package:agentctl/src/workspace/domain/locks.dart';
import 'package:agentctl/src/workspace/domain/state_file.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import '../_fixture.dart';
import '../support/fake_board.dart';
import '../support/fake_clock.dart';

// lint-allow: smriti/test-mirror — FakeClock injection across several modules' clock call sites
void main() {
  late Directory dir;
  late FakeClock clock;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('agentctl_clock_sites_');
    clock = FakeClock(start: DateTime.utc(2026, 3, 4, 5, 6, 7));
  });
  tearDown(() => dir.deleteSync(recursive: true));

  test("readJson quarantines a damaged file under the FakeClock's microseconds (A8)", () {
    final String path = p.join(dir.path, 'state.json');
    File(path).writeAsStringSync('{"n": ');
    expect(
      readJson(
        path,
        (Map<String, Object?> j) => j['n'],
        clock: clock,
        files: const IoFileStore(),
        log: (_) {},
      ),
      isNull,
    );
    final int stamp = DateTime.utc(2026, 3, 4, 5, 6, 7).microsecondsSinceEpoch;
    expect(File(path).existsSync(), isFalse);
    expect(File('$path.corrupt-$stamp').readAsStringSync(), '{"n": ');
  });

  test('RunLock.acquire writes started from the FakeClock (A8)', () {
    final String path = p.join(dir.path, 'run.lock');
    final RunLock lock = RunLock.acquire(
      path,
      locks: const IoLockStore(),
      clock: clock,
    );
    addTearDown(lock.release);
    final Map<String, Object?> record =
        jsonDecode(File(path).readAsStringSync()) as Map<String, Object?>;
    expect(record['started'], '2026-03-04T05:06:07.000Z');
  });

  test('InProgress.refresh writes savedAt from the given now (A8)', () {
    final String path = p.join(dir.path, 'current.json');
    InProgress(
      chain: '01',
      key: '01-01/green',
      role: 'implementer',
      rung: 1,
      attempt: 1,
      session: 's',
      model: 'sonnet',
      effort: 'medium',
      savedAt: DateTime.utc(2020),
    ).save(path, files: const IoFileStore());
    InProgress.refresh(
      path,
      clock.now(),
      files: const IoFileStore(),
      clock: clock,
    );
    expect(
      InProgress.load(path, files: const IoFileStore(), clock: clock)!.savedAt,
      DateTime.utc(2026, 3, 4, 5, 6, 7),
    );
  });

  test("the default chain start in tracking is the FakeClock's day at UTC "
      'midnight (A8)', () async {
    final Fixture f = await Fixture.create();
    addTearDown(() => f.dir.deleteSync(recursive: true));
    final (List<ChainSlot>? slots, _) = await chainFields(
      FakeBoard(),
      Plan.load(f.ws, 'topic'),
      7,
      const AgentctlConfig(
        board: BoardConfig(
          owner: 'o',
          number: 1,
          fields: <String, String>{},
          statuses: <BoardStatus, String>{},
        ),
        stepsPerDay: 100,
      ),
      clock: clock,
    );
    expect(slots!.first.start, DateTime.utc(2026, 3, 4));
  });

  test(
    "deps markResolved sets the lock's mtime to the FakeClock's now (A8)",
    () async {
      final Fixture f = await Fixture.create();
      addTearDown(() => f.dir.deleteSync(recursive: true));
      final File lock = File(f.ws.abs('pubspec.lock'))..writeAsStringSync('');
      markResolved(f.ws, clock: clock);
      expect(
        lock.lastModifiedSync().toUtc(),
        DateTime.utc(2026, 3, 4, 5, 6, 7),
      );
    },
  );
}
