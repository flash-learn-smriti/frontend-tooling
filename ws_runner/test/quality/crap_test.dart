import 'package:test/test.dart';
import 'package:ws_runner/src/quality/context.dart';
import 'package:ws_runner/src/quality/crap.dart';

void main() {
  group('crap', () {
    test('reports a high-complexity function below the coverage threshold', () {
      const String source = '''
void risky(int value) {
  if (value > 0) {}
  if (value > 1) {}
  if (value > 2) {}
  if (value > 3) {}
  if (value > 4) {}
  if (value > 5) {}
  if (value > 6) {}
  if (value > 7) {}
  if (value > 8) {}
}
''';
      final QualityContext context = QualityContext(
        <String, String>{'lib/risky.dart': source},
        evidence: <String, Object?>{
          'lines': <String, Map<String, int>>{
            'lib/risky.dart': <String, int>{
              '2': 1,
              '3': 0,
              '4': 0,
              '5': 0,
              '6': 0,
              '7': 0,
              '8': 0,
              '9': 0,
              '10': 0,
              '11': 0,
            },
          },
        },
      );

      checkCrap(context);

      expect(context.findings, hasLength(1));
      expect(context.findings.single.message, contains('risky'));
      expect(context.findings.single.message, contains('CRAP'));
    });

    test('does not report a complex function when all its lines are hit', () {
      const String source = '''
void risky(int value) {
  if (value > 0) {}
  if (value > 1) {}
  if (value > 2) {}
  if (value > 3) {}
  if (value > 4) {}
  if (value > 5) {}
  if (value > 6) {}
  if (value > 7) {}
  if (value > 8) {}
}
''';
      final QualityContext context = QualityContext(
        <String, String>{'lib/risky.dart': source},
        evidence: <String, Object?>{
          'lines': <String, Map<String, int>>{
            'lib/risky.dart': <String, int>{
              for (int line = 2; line <= 11; line++) '$line': 1,
            },
          },
        },
      );

      checkCrap(context);

      expect(context.findings, isEmpty);
    });

    test(
      'excludes nested function lines from the enclosing function coverage',
      () {
        const String source = '''
void outer(int value) {
  if (value > 0) {}
  if (value > 1) {}
  if (value > 2) {}
  if (value > 3) {}
  if (value > 4) {}
  if (value > 5) {}
  if (value > 6) {}
  if (value > 7) {}
  if (value > 8) {}
  void nested() {
    if (value > 9) {}
    if (value > 10) {}
  }
}
''';
        final QualityContext context = QualityContext(
          <String, String>{'lib/risky.dart': source},
          evidence: <String, Object?>{
            'lines': <String, Map<String, int>>{
              'lib/risky.dart': <String, int>{
                for (int line = 3; line <= 11; line++) '$line': 0,
                '12': 1,
                '13': 1,
                '14': 1,
                '15': 1,
              },
            },
          },
        );

        checkCrap(context);

        expect(context.findings, hasLength(1));
        expect(context.findings.single.message, contains('outer'));
      },
    );

    test('excludes multiline nested callable ranges from outer coverage', () {
      const String source = '''
void outer() {
  void a() {
  } void b() {
    print(1); }
  if (true) {} if (true) {} if (true) {} if (true) {} if (true) {}
}
''';
      final QualityContext context = QualityContext(
        <String, String>{'lib/risky.dart': source},
        evidence: <String, Object?>{
          'lines': <String, Map<String, int>>{
            'lib/risky.dart': <String, int>{'4': 1, '5': 0},
          },
        },
      );

      checkCrap(context);

      expect(context.findings, hasLength(1));
      expect(context.findings.single.message, contains('outer'));
      expect(context.findings.single.message, contains('CRAP 42.0'));
    });

    test('does not skip same-line outer code after an arrow callable', () {
      const String source = '''
void outer() {
  void b() => print(1);
  if (true) {} if (true) {} if (true) {} if (true) {} if (true) {}
}
''';
      final QualityContext context = QualityContext(
        <String, String>{'lib/risky.dart': source},
        evidence: <String, Object?>{
          'lines': <String, Map<String, int>>{
            'lib/risky.dart': <String, int>{'2': 1, '3': 0},
          },
        },
      );

      checkCrap(context);

      expect(context.findings, hasLength(1));
      expect(context.findings.single.message, contains('outer'));
      expect(context.findings.single.message, contains('CRAP 42.0'));
    });

    test('marks an uninstrumented executable callable unavailable', () {
      const String source = '''
void covered() { print(1); }
void uncovered() { print(2); }
''';
      final QualityContext context = QualityContext(
        <String, String>{'lib/service.dart': source},
        evidence: <String, Object?>{
          'lines': <String, Map<String, int>>{
            'lib/service.dart': <String, int>{'1': 1},
          },
        },
      );

      checkCrap(context);

      expect(context.missing, contains('crap'));
    });

    test('marks absent coverage unavailable', () {
      final QualityContext context = QualityContext(<String, String>{
        'lib/service.dart': 'void run() { if (true) {} }',
      });

      checkCrap(context);

      expect(context.findings, isEmpty);
      expect(context.missing, contains('crap'));
    });

    test('marks malformed coverage unavailable', () {
      final QualityContext context = QualityContext(
        <String, String>{'lib/service.dart': 'void run() { if (true) {} }'},
        evidence: <String, Object?>{'lines': 'invalid'},
      );

      checkCrap(context);

      expect(context.findings, isEmpty);
      expect(context.missing, contains('crap'));
    });

    test('accepts noncanonical numeric line keys without crashing', () {
      const String source = '''
void risky(int value) {
  if (value > 0) {}
  if (value > 1) {}
  if (value > 2) {}
  if (value > 3) {}
  if (value > 4) {}
  if (value > 5) {}
  if (value > 6) {}
  if (value > 7) {}
  if (value > 8) {}
}
''';
      final QualityContext context = QualityContext(
        <String, String>{'lib/risky.dart': source},
        evidence: <String, Object?>{
          'lines': <String, Map<String, int>>{
            'lib/risky.dart': <String, int>{
              for (int line = 3; line <= 11; line++) '0$line': 0,
            },
          },
        },
      );

      checkCrap(context);

      expect(context.findings, hasLength(1));
      expect(context.findings.single.message, contains('CRAP'));
    });

    test(
      'marks missing file evidence unavailable and evaluates other files',
      () {
        const String risky = '''
void risky(int value) {
  if (value > 0) {}
  if (value > 1) {}
  if (value > 2) {}
  if (value > 3) {}
  if (value > 4) {}
  if (value > 5) {}
  if (value > 6) {}
  if (value > 7) {}
  if (value > 8) {}
}
''';
        final QualityContext context = QualityContext(
          <String, String>{
            'lib/missing.dart': risky,
            'lib/measured.dart': risky,
          },
          evidence: <String, Object?>{
            'lines': <String, Map<String, int>>{
              'lib/measured.dart': <String, int>{
                for (int line = 3; line <= 11; line++) '$line': 0,
              },
            },
          },
        );

        checkCrap(context);

        expect(context.missing, contains('crap'));
        expect(context.findings, hasLength(1));
        expect(context.findings.single.path, 'lib/measured.dart');
      },
    );

    test('accepts functions without instrumented lines', () {
      final QualityContext context = QualityContext(
        <String, String>{'lib/service.dart': 'void run() {}'},
        evidence: <String, Object?>{
          'lines': <String, Map<String, int>>{
            'lib/service.dart': <String, int>{},
          },
        },
      );

      checkCrap(context);

      expect(context.findings, isEmpty);
    });

    test(
      'marks empty line evidence unavailable for an executable arrow body',
      () {
        final QualityContext context = QualityContext(
          <String, String>{'lib/service.dart': 'void f() => print(1);'},
          evidence: <String, Object?>{
            'lines': <String, Map<String, int>>{
              'lib/service.dart': <String, int>{},
            },
          },
        );

        checkCrap(context);

        expect(context.findings, isEmpty);
        expect(context.missing, contains('crap'));
      },
    );

    test('evaluates each of many flat functions without missing evidence', () {
      final String source = List<String>.generate(
        128,
        (int index) => 'void f$index() { print($index); }',
      ).join('\n');
      final QualityContext context = QualityContext(
        <String, String>{'lib/flat.dart': source},
        evidence: <String, Object?>{
          'lines': <String, Map<String, int>>{
            'lib/flat.dart': <String, int>{
              for (int line = 1; line <= 128; line++) '$line': 1,
            },
          },
        },
      );

      checkCrap(context);

      expect(context.findings, isEmpty);
      expect(context.missing, isEmpty);
    });

    test('scores a one-line callable sharing its line with a closure', () {
      final QualityContext context = QualityContext(
        <String, String>{
          'lib/a.dart':
              'int f(List<int> xs) => xs.where((int x) => x > 0).length;',
        },
        evidence: <String, Object?>{
          'lines': <String, Map<String, int>>{
            'lib/a.dart': <String, int>{'1': 1},
          },
        },
      );
      checkCrap(context);
      expect(context.findings, isEmpty);
      expect(context.missing, isEmpty);
    });
  });
}
