import 'dart:convert';
import 'dart:io';

import 'package:agentctl/src/chain/domain/ledger.dart';
import 'package:agentctl/src/workspace/data/io/io_file_store.dart';
import 'package:agentctl/src/workspace/data/io/system_clock.dart';
import 'package:agentctl/src/workspace/data/memory_file_store.dart';
import 'package:agentctl/src/workspace/domain/state_file.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

const IoFileStore _kIo = IoFileStore();
const SystemClock _kClock = SystemClock();

void main() {
  late Directory dir;
  late String path;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('agentctl_state_file_');
    path = p.join(dir.path, 'nested', 'state.json');
  });
  tearDown(() => dir.deleteSync(recursive: true));

  List<String> names() => <String>[
    for (final FileSystemEntity e in Directory(p.dirname(path)).listSync())
      p.basename(e.path),
  ]..sort();

  int count(Map<String, Object?> j) => (j['n']! as num).toInt();

  group('writeAtomic', () {
    test('writes the text and leaves no temp file', () {
      writeAtomic(path, '{"n": 1}', files: _kIo);
      expect(File(path).readAsStringSync(), '{"n": 1}');
      expect(names(), <String>['state.json']);
    });

    test('an interrupted write leaves the old content readable', () {
      writeAtomic(path, '{"n": 1}', files: _kIo);
      File('$path.tmp').writeAsStringSync('{"n": ');
      expect(readJson(path, count, files: _kIo, clock: _kClock), 1);
      expect(names(), <String>['state.json', 'state.json.tmp']);
    });

    test('replaces what was there', () {
      writeAtomic(path, '{"n": 1}', files: _kIo);
      writeAtomic(path, '{"n": 2}', files: _kIo);
      expect(readJson(path, count, files: _kIo, clock: _kClock), 2);
      expect(names(), <String>['state.json']);
    });
  });

  group('readJson', () {
    test('a missing file is null and creates nothing', () {
      expect(readJson(path, count, files: _kIo, clock: _kClock), isNull);
      expect(Directory(p.dirname(path)).existsSync(), isFalse);
    });

    test('a truncated file is quarantined and read as absent', () {
      writeAtomic(path, '{"n": 1}', files: _kIo);
      File(path).writeAsStringSync('{"n": ');
      final List<String> log = <String>[];
      expect(
        readJson(path, count, log: log.add, files: _kIo, clock: _kClock),
        isNull,
      );
      expect(File(path).existsSync(), isFalse);
      final String moved = names().single;
      expect(moved, startsWith('state.json.corrupt-'));
      expect(File(p.join(p.dirname(path), moved)).readAsStringSync(), '{"n": ');
      expect(log, hasLength(1));
      expect(log.single, contains(moved));
    });

    test('a file of the wrong shape is quarantined too', () {
      writeAtomic(path, '{"n": "one"}', files: _kIo);
      expect(readJson(path, count, files: _kIo, clock: _kClock), isNull);
      expect(names().single, startsWith('state.json.corrupt-'));
      writeAtomic(path, '[1, 2]', files: _kIo);
      expect(readJson(path, count, files: _kIo, clock: _kClock), isNull);
      expect(names(), hasLength(2));
    });

    test('a file that is not valid UTF-8 is quarantined', () {
      File(path)
        ..parent.createSync(recursive: true)
        ..writeAsBytesSync(<int>[0xff, 0xfe, 0xc3, 0x28]);
      expect(readJson(path, count, files: _kIo, clock: _kClock), isNull);
      expect(File(path).existsSync(), isFalse);
      expect(names().single, startsWith('state.json.corrupt-'));
    });

    test('a quarantined file never blocks the next write', () {
      File(path)
        ..parent.createSync(recursive: true)
        ..writeAsStringSync('nope');
      expect(readJson(path, count, files: _kIo, clock: _kClock), isNull);
      writeAtomic(path, '{"n": 3}', files: _kIo);
      expect(readJson(path, count, files: _kIo, clock: _kClock), 3);
    });
  });

  group('InProgress', () {
    InProgress record({DateTime? savedAt}) => InProgress(
      chain: '01',
      key: '01-01/green',
      role: 'implementer',
      rung: 2,
      attempt: 3,
      session: 's',
      model: 'sonnet',
      effort: 'medium',
      savedAt: savedAt,
    );

    test('load quarantines a record of the wrong shape', () {
      File(path)
        ..parent.createSync(recursive: true)
        ..writeAsStringSync(jsonEncode(<String, String>{'chain': '01'}));
      expect(InProgress.load(path, files: _kIo, clock: _kClock), isNull);
      expect(names().single, startsWith('state.json.corrupt-'));
    });

    test('keeps when it was saved, and reads an old record without it', () {
      final DateTime at = DateTime.utc(2026, 10, 4, 12);
      record(savedAt: at).save(path, files: _kIo);
      expect(InProgress.load(path, files: _kIo, clock: _kClock)!.savedAt, at);
      final Map<dynamic, dynamic> old =
          (jsonDecode(File(path).readAsStringSync()) as Map<dynamic, dynamic>)
            ..remove('savedAt');
      File(path).writeAsStringSync(jsonEncode(old));
      expect(
        InProgress.load(path, files: _kIo, clock: _kClock)!.savedAt,
        isNull,
      );
    });

    test('refresh and clear go through the injected store', () {
      final MemoryFileStore files = MemoryFileStore();
      record(savedAt: DateTime.utc(2026)).save('/s/p.json', files: files);
      final DateTime at = DateTime.utc(2026, 10, 5);
      InProgress.refresh('/s/p.json', at, files: files, clock: _kClock);
      expect(
        InProgress.load('/s/p.json', files: files, clock: _kClock)!.savedAt,
        at,
      );
      InProgress.clear('/s/p.json', files: files);
      expect(files.exists('/s/p.json'), isFalse);
      expect(dir.listSync(), isEmpty);
    });

    test('refresh moves savedAt and nothing else', () {
      record(savedAt: DateTime.utc(2026, 10, 4, 12)).save(path, files: _kIo);
      final DateTime later = DateTime.utc(2026, 10, 4, 12, 7);
      InProgress.refresh(path, later, files: _kIo, clock: _kClock);
      final InProgress r = InProgress.load(path, files: _kIo, clock: _kClock)!;
      expect(r.savedAt, later);
      expect(r.session, 's');
      expect(r.attempt, 3);
    });

    test('refresh of a missing record writes nothing', () {
      InProgress.refresh(path, DateTime.utc(2026), files: _kIo, clock: _kClock);
      expect(File(path).existsSync(), isFalse);
    });
  });
}
