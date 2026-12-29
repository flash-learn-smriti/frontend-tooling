import 'dart:convert';
import 'dart:io';

import 'package:agentctl/src/chain/domain/halt_memory.dart';
import 'package:agentctl/src/workspace/data/io/io_file_store.dart';
import 'package:agentctl/src/workspace/data/io/system_clock.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  late Directory dir;
  late String path;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('agentctl_halt_record_');
    path = p.join(dir.path, 'nested', 'halt-01.json');
  });
  tearDown(() => dir.deleteSync(recursive: true));

  HaltRecord record() => const HaltRecord(
    key: '01-01/green',
    where: '01-01/green',
    reason: 'ladder spent',
    head: 'h1',
    tree: 't1',
    plan: 'p1',
    report: 'r.md',
    exhausted: true,
    overridable: true,
  );

  test('toJson writes key, where, reason, head, tree, plan, report, '
      'exhausted, overridable in order (A6)', () {
    expect(
      jsonEncode(record().toJson()),
      '{"key":"01-01/green","where":"01-01/green","reason":"ladder spent",'
      '"head":"h1","tree":"t1","plan":"p1","report":"r.md",'
      '"exhausted":true,"overridable":true}',
    );
  });

  test('overridable defaults to false and is written (A6)', () {
    const HaltRecord r = HaltRecord(
      key: 'k',
      where: 'w',
      reason: 'why',
      head: 'h',
      tree: 't',
      plan: 'p',
      report: 'r',
      exhausted: false,
    );
    expect(r.overridable, isFalse);
    expect(
      jsonEncode(r.toJson()),
      '{"key":"k","where":"w","reason":"why","head":"h","tree":"t",'
      '"plan":"p","report":"r","exhausted":false,"overridable":false}',
    );
  });

  test('fromJson reads bools as == true and round-trips a full record '
      '(A10)', () {
    final HaltRecord full = record();
    expect(HaltRecord.fromJson(full.toJson()), full);
    final HaltRecord loose = HaltRecord.fromJson(<String, Object?>{
      ...full.toJson(),
      'exhausted': 'true',
      'overridable': 1,
    });
    expect(loose.exhausted, isFalse);
    expect(loose.overridable, isFalse);
    final Map<String, Object?> missing = Map<String, Object?>.of(full.toJson())
      ..remove('overridable');
    expect(HaltRecord.fromJson(missing).overridable, isFalse);
  });

  test('save then load returns an equal record and load of a missing path '
      'is null (A10)', () {
    expect(
      HaltRecord.load(
        path,
        files: const IoFileStore(),
        clock: const SystemClock(),
      ),
      isNull,
    );
    record().save(path, files: const IoFileStore());
    expect(
      HaltRecord.load(
        path,
        files: const IoFileStore(),
        clock: const SystemClock(),
      ),
      record(),
    );
    expect(File(path).readAsStringSync(), jsonEncode(record().toJson()));
  });

  test('matches is true only when head, tree and plan all equal (A10)', () {
    final HaltRecord r = record();
    bool m(String h, String t, String pl) =>
        r.matches(HaltState(head: h, tree: t, plan: pl));
    expect(m('h1', 't1', 'p1'), isTrue);
    expect(m('x', 't1', 'p1'), isFalse);
    expect(m('h1', 'x', 'p1'), isFalse);
    expect(m('h1', 't1', 'x'), isFalse);
  });
}
