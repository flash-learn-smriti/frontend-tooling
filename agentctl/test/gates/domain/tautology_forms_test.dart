import 'package:agentctl/src/gates/domain/tautology_forms.dart';
import 'package:test/test.dart';

void main() {
  const Set<String> subjects = <String>{'answer'};

  test('two calls of the subject with the same text is a self-comparison', () {
    expect(
      tautologyForm('expect(answer(7), answer(7));', subjects),
      'self-comparison',
    );
  });

  test('two calls of the subject with different arguments is not flagged', () {
    expect(tautologyForm('expect(answer(7), answer(8));', subjects), isNull);
  });

  test('a case that compares a subject call with a literal is not flagged', () {
    expect(tautologyForm('expect(answer(7), 42);', subjects), isNull);
  });

  test('a self-comparison of a non-subject call is not a subject form', () {
    expect(tautologyForm('expect(sum(7), sum(7));', subjects), 'no-subject');
  });

  test('a body that never names the subject is no-subject', () {
    expect(tautologyForm('expect(1 + 1, 2);', subjects), 'no-subject');
  });

  test('expect(true, isTrue) never names the subject', () {
    expect(tautologyForm('expect(true, isTrue);', subjects), 'no-subject');
  });

  test('a subject name inside a longer identifier does not count', () {
    expect(tautologyForm('expect(answers(3), 3);', subjects), 'no-subject');
  });
}
