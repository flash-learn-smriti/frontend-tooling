import 'package:agentctl/src/plan/domain/entities/amendment.dart';
import 'package:fpdart/fpdart.dart';
import 'package:test/test.dart';

Map<String, Object?> _edit(String path, String content) => {
  'path': path,
  'content': content,
};

void main() {
  test('cannot_amend is refused with its summary (A12)', () {
    final result = Amendment.fromResult({
      'status': 'cannot_amend',
      'summary': 'needs a Decision',
      'edits': [_edit('a.md', 'x')],
    });

    expect(
      result,
      const Left<String, Amendment>(
        'the plan-amender could not amend the step: needs a Decision',
      ),
    );
  });

  test('amended with no edit is refused (A12)', () {
    final result = Amendment.fromResult({
      'status': 'amended',
      'summary': 'nothing',
      'edits': <Object?>[],
    });

    expect(
      result,
      const Left<String, Amendment>('the plan-amender returned no edit'),
    );
  });

  test('an edit with an empty path is refused (A12)', () {
    final result = Amendment.fromResult({
      'status': 'amended',
      'summary': 's',
      'edits': [_edit('a.md', 'x'), _edit('', 'y')],
    });

    expect(
      result,
      const Left<String, Amendment>(
        'the plan-amender returned an edit with no path',
      ),
    );
  });

  test('two edits of one path are refused, naming the path (A12)', () {
    final result = Amendment.fromResult({
      'status': 'amended',
      'summary': 's',
      'edits': [_edit('a.md', 'x'), _edit('b.md', 'y'), _edit('a.md', 'z')],
    });

    expect(
      result,
      const Left<String, Amendment>('the plan-amender edited a.md twice'),
    );
  });

  test('two good edits parse in order with the summary (A12)', () {
    final result = Amendment.fromResult({
      'status': 'amended',
      'summary': 'added a case',
      'edits': [_edit('z.md', 'one'), _edit('a.md', 'two')],
    });

    final amendment = result.getRight().toNullable();
    expect(amendment, isNotNull);
    expect(amendment!.summary, 'added a case');
    expect(amendment.edits.keys.toList(), ['z.md', 'a.md']);
    expect(amendment.edits.values.toList(), ['one', 'two']);
  });

  test('wrongly typed fields are a Left or empty text, never a throw', () {
    final badPath = Amendment.fromResult({
      'status': 'amended',
      'summary': 's',
      'edits': [
        {'path': 5, 'content': 'x'},
      ],
    });
    expect(
      badPath,
      const Left<String, Amendment>(
        'the plan-amender returned an edit with no path',
      ),
    );

    final badText = Amendment.fromResult({
      'status': 'amended',
      'summary': 5,
      'edits': [
        {'path': 'a.md', 'content': 1},
      ],
    });
    final amendment = badText.getRight().toNullable();
    expect(amendment!.summary, '');
    expect(amendment.edits, {'a.md': ''});
  });
}
