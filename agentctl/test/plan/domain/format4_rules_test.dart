import 'package:test/test.dart';

import '../../_fixture.dart';

const String _kPlan = 'docs/specs/topic/plan.md';
const String _kReq = 'docs/specs/topic/requirements.md';
const String _kNote = 'docs/specs/topic/notes/d1_x.md';

String _decisionNote({String kind = 'decision', String body = 'Why.'}) =>
    '---\ntags: [spec-note]\ntopic: topic\nkind: $kind\nid: D1\n---\n$body\n';

void main() {
  late Fixture f;

  setUp(() async {
    f = (await Fixture.create())
      ..write(_kPlan, kPlan4)
      ..write(_kNote, _decisionNote());
  });
  tearDown(() => f.dispose());

  test('a format-4 plan reports a note whose kind is not one of the six '
      '(A12)', () {
    f.write(_kNote, _decisionNote(kind: 'decison'));
    expect(
      planIssuesOf(f),
      contains(
        '$_kNote: kind must be one of '
        'behaviour, component, decision, entity, rule, term',
      ),
    );
  });

  test('a format-4 plan reports a Decisions table row left in plan.md '
      '(A12)', () {
    f.write(_kPlan, '$kPlan4\n| D7 | x | y |\n');
    expect(
      planIssuesOf(f),
      contains(
        '$_kPlan: format 4 keeps decisions in notes; D7 is still a Decisions '
        'table row',
      ),
    );
  });

  test('a format-4 plan reports an inline acceptance bullet left in '
      'requirements.md (A12)', () {
    final String req = f.ws.read(_kReq);
    f.write(_kReq, '$req\n- **A1** — Given a thing, then another.\n');
    expect(
      planIssuesOf(f),
      contains(
        '$_kReq: format 4 keeps acceptance examples in notes; A1 is still an '
        'inline bullet',
      ),
    );
  });

  test('a format-4 plan reports a dangling note link and a copied line '
      '(A12)', () {
    const String copied =
        'Because the switch is one line the whole spec can be judged at once.';
    f
      ..write(_kNote, _decisionNote(body: copied))
      ..write(_kPlan, '$kPlan4\n[[specs/topic/notes/missing]]\n$copied\n');
    final List<String> issues = planIssuesOf(f);
    expect(
      issues,
      contains('$_kPlan: [[specs/topic/notes/missing]] resolves to no note'),
    );
    expect(
      issues,
      contains(contains('$_kPlan: a line of notes/d1_x.md is copied here')),
    );
  });

  test('a format-3 plan reports no old-form or note issue and still resolves '
      'its decision table (A13)', () {
    f
      ..write(_kPlan, kPlan2.replaceFirst('format: 2', 'format: 3'))
      ..delete(_kNote)
      ..write(
        _kReq,
        '${f.ws.read(_kReq)}\n- **A1** — Given a thing, then more.\n',
      );
    final List<String> issues = planIssuesOf(f);
    expect(issues, isNot(contains(contains('format 4'))));
    expect(issues, isNot(contains(contains('notes/'))));
    expect(issues, isNot(contains(contains('decision D1 has no note'))));
  });

  test('a format-4 plan still reports its version and Versions table issues '
      '(A13)', () {
    f.write(
      'docs/specs/topic/chains/01-first/01-01-a.md',
      stepFile2(fields: <String, String>{'version': '0.2.0'}),
    );
    expect(
      planIssuesOf(f),
      contains(
        'docs/specs/topic/plan.md: Versions: no table under ## Versions, but '
        'steps set version:',
      ),
    );
  });
}
