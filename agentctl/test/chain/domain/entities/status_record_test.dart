import 'dart:convert';

import 'package:agentctl/src/chain/domain/entities/status_record.dart';
import 'package:test/test.dart';

void main() {
  final DateTime since = DateTime.utc(2026, 10, 14, 8);
  final DateTime last = DateTime.utc(2026, 10, 14, 9);
  final DateTime until = DateTime.utc(2026, 10, 14, 10);

  StatusRecord full() => StatusRecord(
    pid: 42,
    since: since,
    chain: '04',
    key: '04-14',
    role: 'test-writer',
    model: 'sonnet',
    state: 'sleeping',
    until: until,
    lastEvent: last,
  );

  test('toJson writes pid, since, chain, key, role, model, state, until, '
      'last_event in that order (A15)', () {
    expect(
      jsonEncode(full().toJson()),
      '{"pid":42,"since":"2026-10-14T08:00:00.000Z","chain":"04",'
      '"key":"04-14","role":"test-writer","model":"sonnet",'
      '"state":"sleeping","until":"2026-10-14T10:00:00.000Z",'
      '"last_event":"2026-10-14T09:00:00.000Z"}',
    );
  });

  test('toJson omits every null field (A15)', () {
    final StatusRecord record = StatusRecord(
      pid: 7,
      since: since,
      lastEvent: last,
    );
    expect(
      jsonEncode(record.toJson()),
      '{"pid":7,"since":"2026-10-14T08:00:00.000Z",'
      '"last_event":"2026-10-14T09:00:00.000Z"}',
    );
  });

  test('dates are written as UTC ISO strings (A15)', () {
    final DateTime local = DateTime.parse('2026-10-14T08:00:00+06:00');
    final Map<String, Object?> json = StatusRecord(
      pid: 1,
      since: local,
      lastEvent: local,
    ).toJson();
    expect(json['since'], '2026-10-14T02:00:00.000Z');
    expect(json['last_event'], '2026-10-14T02:00:00.000Z');
  });

  test('fromJson reads a full record and round-trips (A15)', () {
    final Map<String, Object?> json = full().toJson();
    final StatusRecord read = StatusRecord.fromJson(json);
    expect(read, full());
    expect(read.toJson(), json);
  });

  test('fromJson tolerates missing pid, dates and fields with defaults '
      '(A15)', () {
    final DateTime epoch = DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);
    final StatusRecord read = StatusRecord.fromJson(<String, Object?>{});
    expect(read.pid, 0);
    expect(read.since, epoch);
    expect(read.lastEvent, epoch);
    expect(read.chain, isNull);
    expect(read.key, isNull);
    expect(read.role, isNull);
    expect(read.model, isNull);
    expect(read.state, isNull);
    expect(read.until, isNull);
  });

  test('copyWith with until null clears it (A15)', () {
    expect(full().copyWith(until: null).until, isNull);
  });
}
