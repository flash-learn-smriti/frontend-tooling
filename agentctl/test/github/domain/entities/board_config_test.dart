import 'package:agentctl/src/github/domain/entities/board_config.dart' as ent;
import 'package:test/test.dart';

void main() {
  test('boardStatusKeys maps the six yaml keys to the six statuses in '
      'config.yaml order (A11)', () {
    expect(ent.boardStatusKeys.keys.toList(), <String>[
      'backlog',
      'draft',
      'ready',
      'in_progress',
      'in_review',
      'done',
    ]);
    expect(ent.boardStatusKeys.values.toList(), <ent.BoardStatus>[
      ent.BoardStatus.backlog,
      ent.BoardStatus.draft,
      ent.BoardStatus.ready,
      ent.BoardStatus.inProgress,
      ent.BoardStatus.inReview,
      ent.BoardStatus.done,
    ]);
  });

  test('boardFieldKeys lists status, priority, size, estimate, start, target '
      '(A11)', () {
    expect(ent.boardFieldKeys, <String>[
      'status',
      'priority',
      'size',
      'estimate',
      'start',
      'target',
    ]);
  });

  test('two BoardConfigs with the same values are equal (A11)', () {
    ent.BoardConfig build({int number = 1}) => ent.BoardConfig(
      owner: 'o',
      number: number,
      fields: <String, String>{'status': 'Status'},
      statuses: <ent.BoardStatus, String>{ent.BoardStatus.done: 'Done'},
    );
    // lint-allow: smriti/vacuous-asserts — checks == on two separately built values
    expect(build(), build());
    // lint-allow: smriti/vacuous-asserts — checks hashCode on two separately built values
    expect(build().hashCode, build().hashCode);
    expect(build(), isNot(build(number: 2)));
  });
}
