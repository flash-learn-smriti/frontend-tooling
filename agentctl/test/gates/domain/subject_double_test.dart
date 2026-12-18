import 'package:agentctl/src/gates/domain/subject_double.dart';
import 'package:test/test.dart';

List<(String, int)> _hits(Set<String> subjects, String src) => subjectDoubles(
  subjects,
  src,
).map((SubjectDouble h) => (h.type, h.line)).toList();

void main() {
  test('a Mock class extending Mock and implementing a subject is flagged', () {
    expect(
      _hits(<String>{
        'Foo',
      }, 'import "x.dart";\n\nclass MockFoo extends Mock implements Foo {}\n'),
      <(String, int)>[('Foo', 3)],
    );
  });

  test('a Fake class implementing a subject is flagged', () {
    expect(
      _hits(<String>{'Foo'}, 'class FakeFoo extends Fake implements Foo {}\n'),
      <(String, int)>[('Foo', 1)],
    );
  });

  test('a MockBloc implementing a bloc subject flags the bloc', () {
    expect(
      _hits(
        <String>{'FooBloc'},
        'void main() {}\n\nclass MockFooBloc extends MockBloc<FooEvent, FooState> implements FooBloc {}\n',
      ),
      <(String, int)>[('FooBloc', 3)],
    );
  });

  test('implements a subject alone is flagged', () {
    expect(
      _hits(<String>{'Foo'}, 'class Stub implements Foo {}\n'),
      <(String, int)>[('Foo', 1)],
    );
  });

  test('a double of a type that is not a subject is not flagged', () {
    expect(
      _hits(<String>{'Foo'}, 'class MockBar extends Mock implements Bar {}\n'),
      isEmpty,
    );
  });

  test('a commented or quoted mention of a double is ignored', () {
    expect(
      _hits(
        <String>{'Foo'},
        '// class MockFoo extends Mock implements Foo {}\n'
        "const String note = 'Mock Foo and Fake Foo';\n",
      ),
      isEmpty,
    );
  });

  test('no subjects means no hits', () {
    expect(
      _hits(<String>{}, 'class MockFoo extends Mock implements Foo {}\n'),
      isEmpty,
    );
  });
}
