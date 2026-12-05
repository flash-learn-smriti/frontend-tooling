import 'dart:convert';

import 'package:agentctl/src/chain/domain/entities/finding.dart';
import 'package:agentctl/src/chain/domain/entities/review_state.dart';
import 'package:agentctl/src/chain/presentation/run/run_records.dart';
import 'package:agentctl/src/reporting/domain/run_stats.dart';
import 'package:agentctl/src/workspace/domain/file_store.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import '../../../support/run_unit.dart';

void main() {
  late RunUnit u;
  late RunRecords records;

  Finding finding(String id, {bool refuted = false, bool deferred = false}) =>
      Finding(
        id: id,
        data: <String, Object?>{'title': id},
        refuted: refuted,
        deferred: deferred,
      );

  void saveReview(String stage, ReviewState state) => u.files.write(
    u.paths.review(u.ctx.tag, stage),
    jsonEncode(state.toJson()),
  );

  setUp(() {
    u = RunUnit();
    records = RunRecords(
      ctx: u.ctx,
      store: u.store,
      ws: u.ws,
      paths: u.paths,
      clock: u.clock,
    );
  });

  test('reviewState is null with no file, and with a damaged one, which is '
      'set aside (A17)', () {
    expect(records.reviewState('spec'), isNull);

    final String path = u.paths.review(u.ctx.tag, 'spec');
    u.files.write(path, '{"trunc');

    expect(records.reviewState('spec'), isNull);
    expect(u.files.exists(path), isFalse);
    final Iterable<String> aside = u.files
        .list(p.dirname(path))
        .toNullable()!
        .map((FileEntry e) => e.path)
        .where((String f) => f.startsWith('$path.corrupt-'));
    expect(aside, hasLength(1));
  });

  test('disputes of a damaged disputes file is empty (A17)', () {
    u.files.write(u.paths.disputes, '{"trunc');

    expect(records.disputes(), isEmpty);
  });

  test("saveDisputes keeps other chains' entries and disputes reads back this "
      "chain's (A17)", () {
    u.files.write(
      u.paths.disputes,
      jsonEncode(<String, Map<String, int>>{
        '02': <String, int>{'other': 1},
      }),
    );

    records.saveDisputes(<String, Object?>{'mine': 2});

    expect(records.disputes(), <String, int>{'mine': 2});
    expect(
      jsonDecode(u.files.read(u.paths.disputes).toNullable()!),
      <String, Map<String, int>>{
        '02': <String, int>{'other': 1},
        u.ctx.tag: <String, int>{'mine': 2},
      },
    );
  });

  test('reviewTallies gives raised, refuted, fixed, deferred per stage; skips missing stage (A17)', () {
    saveReview(
      'spec',
      ReviewState(
        findings: <Finding>[
          finding('F1'),
          finding('F2', refuted: true),
          finding('F3', deferred: true),
          finding('F4'),
        ],
      ),
    );

    final Map<String, ReviewTally> tallies = records.reviewTallies();

    expect(tallies.keys, <String>['spec']);
    expect(tallies['spec']!.raised, 4);
    expect(tallies['spec']!.refuted, 1);
    expect(tallies['spec']!.fixed, 2);
    expect(tallies['spec']!.deferred, 1);
  });
}
