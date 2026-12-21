import 'dart:convert';

import 'package:agentctl/src/chain/domain/entities/finding.dart';
import 'package:agentctl/src/chain/domain/entities/review_state.dart';
import 'package:test/test.dart';

Finding _finding(String json) =>
    Finding.fromJson(jsonDecode(json) as Map<String, Object?>);

ReviewState _state(String json) =>
    ReviewState.fromJson(jsonDecode(json) as Map<String, Object?>);

void main() {
  test('a review state written today reads and re-writes to the same JSON '
      'string (A4)', () {
    const String s =
        '{"posted":true,"complete":false,"reviewed":["01-01"],"findings":['
        '{"id":"S1","data":{"title":"t","file":"lib/a.dart","line":3},'
        '"refuted":true,"skeptic":"not a bug","challenged":true,'
        '"source":"01-01","deferred":false,"defer_reason":"",'
        '"replied":false},'
        '{"id":"S2","data":{"title":"u"},"refuted":false,"skeptic":"",'
        '"challenged":true,"source":"01-01","deferred":true,'
        '"defer_reason":"too big","replied":true}]}';
    expect(jsonEncode(_state(s).toJson()), s);
  });

  test("a finding's JSON keys are in the declared field order (A4)", () {
    final Iterable<String> keys = const Finding(
      id: 'S1',
      data: <String, Object?>{'title': 't'},
      source: '01-01',
    ).toJson().keys;
    expect(keys.toList(), <String>[
      'id',
      'data',
      'refuted',
      'skeptic',
      'challenged',
      'source',
      'deferred',
      'defer_reason',
      'replied',
    ]);
  });

  test('a finding without challenged reads as challenged; without refuted, '
      'deferred or replied as false (A4)', () {
    final Finding f = _finding('{"id":"S1","data":{}}');
    expect(f.challenged, true);
    expect(f.refuted, false);
    expect(f.deferred, false);
    expect(f.replied, false);
  });

  test('a finding without source, skeptic or defer_reason reads them as empty '
      'strings (A4)', () {
    final Finding f = _finding('{"id":"S1","data":{}}');
    expect(f.source, '');
    expect(f.skeptic, '');
    expect(f.deferReason, '');
  });

  test('a review state without complete reads as complete and without posted '
      'as not posted (A4)', () {
    final ReviewState s = _state('{"findings":[]}');
    expect(s.complete, true);
    expect(s.posted, false);
  });

  test('a review state without reviewed reads an empty list (A4)', () {
    expect(_state('{"findings":[]}').reviewed, <String>[]);
  });
}
