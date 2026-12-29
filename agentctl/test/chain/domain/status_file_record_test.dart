import 'dart:convert';
import 'dart:io';

import 'package:agentctl/src/chain/domain/entities/status_record.dart';
import 'package:agentctl/src/chain/domain/status_file.dart';
import 'package:agentctl/src/workspace/data/io/io_file_store.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import '../../support/function_clock.dart';

void main() {
  late Directory dir;
  late String path;
  DateTime now = DateTime.utc(2026, 10, 4, 12);

  setUp(() {
    now = DateTime.utc(2026, 10, 4, 12);
    dir = Directory.systemTemp.createTempSync('agentctl_status_record_');
    path = p.join(dir.path, 'status.json');
  });
  tearDown(() => dir.deleteSync(recursive: true));

  final FunctionClock clock = FunctionClock(() => now, (_) async {});

  StatusFile newFile() =>
      StatusFile(path, clock: clock, files: const IoFileStore(), pid: 42);

  Map<String, Object?> raw() =>
      jsonDecode(File(path).readAsStringSync()) as Map<String, Object?>;

  test('keys after update(chain, state) then update(key, role, model) keep write order (A15)', () {
    newFile()
      ..update(chain: '01', state: 'agent')
      ..update(key: '01-01/green', role: 'implementer', model: 'sonnet');
    expect(raw().keys.toList(), <String>[
      'pid',
      'since',
      'chain',
      'key',
      'role',
      'model',
      'state',
      'last_event',
    ]);
  });

  test('until is written only by the update that gives it and dropped by the next (A15)', () {
    final StatusFile status = newFile()..update(chain: '01', state: 'agent');
    expect(raw(), isNot(contains('until')));
    status.update(state: 'sleeping', until: now.add(const Duration(hours: 1)));
    expect(raw()['until'], '2026-10-04T13:00:00.000Z');
    expect(raw().keys.toList(), <String>[
      'pid',
      'since',
      'chain',
      'state',
      'until',
      'last_event',
    ]);
    status.update(state: 'gate');
    expect(raw(), isNot(contains('until')));
  });

  test('load reads back the record update wrote (A15)', () {
    newFile().update(
      chain: '01',
      key: '01-01/green',
      role: 'implementer',
      model: 'sonnet',
      state: 'agent',
    );
    final StatusRecord r = StatusFile.load(
      path,
      files: const IoFileStore(),
      clock: clock,
    )!;
    expect(r.pid, 42);
    expect(r.since, now);
    expect(r.chain, '01');
    expect(r.key, '01-01/green');
    expect(r.role, 'implementer');
    expect(r.model, 'sonnet');
    expect(r.state, 'agent');
    expect(r.until, isNull);
    expect(r.lastEvent, now);
  });

  test('touch rewrites only last_event, at most every heartbeat (A15)', () {
    final StatusFile status = newFile()
      ..update(chain: '01', key: 'k', state: 'agent');
    final Map<String, Object?> before = raw();
    now = now.add(const Duration(seconds: 10));
    status.touch();
    expect(raw(), before);
    now = now.add(const Duration(seconds: 25));
    status.touch();
    expect(raw(), <String, Object?>{
      ...before,
      'last_event': '2026-10-04T12:00:35.000Z',
    });
    expect(raw().keys.toList(), <String>[
      'pid',
      'since',
      'chain',
      'key',
      'state',
      'last_event',
    ]);
    expect(
      StatusFile.load(
        path,
        files: const IoFileStore(),
        clock: clock,
      )!.lastEvent,
      now,
    );
  });
}
