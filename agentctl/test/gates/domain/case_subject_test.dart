import 'package:agentctl/src/gates/domain/case_subject.dart';
import 'package:test/test.dart';

void main() {
  test('a case that calls the subject constructor is not reported', () {
    expect(
      casesWithoutSubject(
        <String>{'Foo'},
        '''
void main() {
  test('builds a Foo', () {
    expect(Foo(), isNotNull);
  });
}
''',
      ),
      <String>[],
    );
  });

  test('a case that calls a method on a subject variable is not reported', () {
    expect(
      casesWithoutSubject(
        <String>{'Foo'},
        '''
final Foo foo = Foo();

void main() {
  test('reads the total', () {
    expect(foo.total(), 3);
  });
}
''',
      ),
      <String>[],
    );
  });

  test('a case with only literal assertions is reported by its name', () {
    expect(
      casesWithoutSubject(
        <String>{'Foo'},
        '''
void main() {
  test('adds one', () {
    expect(1, 1);
  });
}
''',
      ),
      <String>['adds one'],
    );
  });

  test('a subject built in setUp counts for every case in its group', () {
    expect(
      casesWithoutSubject(
        <String>{'Foo'},
        '''
void main() {
  group('deck', () {
    late Foo foo;
    setUp(() {
      foo = Foo();
    });
    test('first', () {
      expect(1, 1);
    });
    test('second', () {
      expect(2, 2);
    });
  });
}
''',
      ),
      <String>[],
    );
  });

  test('a setUp in one group does not cover the cases of another group', () {
    expect(
      casesWithoutSubject(
        <String>{'Foo'},
        '''
void main() {
  group('deck', () {
    setUp(() {
      foo = Foo();
    });
    test('covered', () {
      expect(1, 1);
    });
  });
  group('other', () {
    test('plain', () {
      expect(2, 2);
    });
  });
}
''',
      ),
      <String>['plain'],
    );
  });

  test('a same-file helper that builds the subject covers its callers', () {
    expect(
      casesWithoutSubject(
        <String>{'Foo'},
        '''
Foo makeFoo() => Foo();

void main() {
  test('uses the helper', () {
    expect(makeFoo(), isNotNull);
  });
}
''',
      ),
      <String>[],
    );
  });

  test('a same-file helper that never names the subject does not cover', () {
    expect(
      casesWithoutSubject(
        <String>{'Foo'},
        '''
int twice() => 2;

void main() {
  test('uses unrelated helper', () {
    expect(twice(), 2);
  });
}
''',
      ),
      <String>['uses unrelated helper'],
    );
  });

  test('reported cases keep their declaration order', () {
    expect(
      casesWithoutSubject(
        <String>{'Foo'},
        '''
void main() {
  test('adds one', () {
    expect(1, 1);
  });
  test('subtracts one', () {
    expect(2, 2);
  });
}
''',
      ),
      <String>['adds one', 'subtracts one'],
    );
  });

  test('a longer identifier containing the subject name does not count', () {
    expect(
      casesWithoutSubject(
        <String>{'Foo'},
        '''
void main() {
  test('wide', () {
    expect(FooBar(), 1);
  });
}
''',
      ),
      <String>['wide'],
    );
  });

  test('a subject named only in a comment or the case name does not count', () {
    expect(
      casesWithoutSubject(
        <String>{'Foo'},
        '''
void main() {
  // Foo() is built elsewhere
  test('names Foo', () {
    expect(1, 1);
  });
}
''',
      ),
      <String>['names Foo'],
    );
  });

  test('no subjects means no reported cases', () {
    expect(
      casesWithoutSubject(<String>{}, '''
void main() {
  test('adds one', () {
    expect(1, 1);
  });
}
'''),
      isEmpty,
    );
  });
}
