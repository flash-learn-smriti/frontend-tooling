import 'package:test/test.dart';
import 'package:ws_runner/src/quality/context.dart';
import 'package:ws_runner/src/quality/crap.dart';

String? _crapReason(Object? lines) {
  final QualityContext context = QualityContext(
    <String, String>{'lib/service.dart': 'void run() { if (true) {} }'},
    evidence: <String, Object?>{'lines': lines},
  );
  checkCrap(context);
  return context.missing['crap'];
}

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

    test('scores exactly at the limit without reporting', () {
      const String source = '''
void risky(int v) {
  if (v > 0) {}
  if (v > 1) {}
  if (v > 2) {}
  if (v > 3) {}
}
''';
      final QualityContext context = QualityContext(
        <String, String>{'lib/risky.dart': source},
        evidence: <String, Object?>{
          'lines': <String, Map<String, int>>{
            'lib/risky.dart': <String, int>{'2': 0, '3': 0, '4': 0, '5': 0},
          },
        },
      );

      checkCrap(context);

      expect(context.findings, isEmpty);
      expect(context.missing, isEmpty);
    });

    test('reports an uncovered function one step over the limit exactly', () {
      const String source = '''
void risky(int v) {
  if (v > 0) {}
  if (v > 1) {}
  if (v > 2) {}
  if (v > 3) {}
  if (v > 4) {}
}
''';
      final QualityContext context = QualityContext(
        <String, String>{'lib/risky.dart': source},
        evidence: <String, Object?>{
          'lines': <String, Map<String, int>>{
            'lib/risky.dart': <String, int>{
              '2': 0,
              '3': 0,
              '4': 0,
              '5': 0,
              '6': 0,
            },
          },
        },
      );

      checkCrap(context);

      expect(
        context.findings.map((QualityFinding finding) => finding.message),
        <String>['risky has CRAP 42.0 (limit 30).'],
      );
    });

    test('names methods, unnamed and named constructors, and closures', () {
      const String source = '''
class Svc {
  void run(int v) {
    if (v > 0) {}
    if (v > 1) {}
    if (v > 2) {}
    if (v > 3) {}
    if (v > 4) {}
  }
  Svc(int v) {
    if (v > 0) {}
    if (v > 1) {}
    if (v > 2) {}
    if (v > 3) {}
    if (v > 4) {}
  }
  Svc.named(int v) {
    if (v > 0) {}
    if (v > 1) {}
    if (v > 2) {}
    if (v > 3) {}
    if (v > 4) {}
  }
}
final Function closure = (int v) {
  if (v > 0) {}
  if (v > 1) {}
  if (v > 2) {}
  if (v > 3) {}
  if (v > 4) {}
};
''';
      final QualityContext context = QualityContext(
        <String, String>{'lib/svc.dart': source},
        evidence: <String, Object?>{
          'lines': <String, Map<String, int>>{
            'lib/svc.dart': <String, int>{
              for (final int line in <int>[3, 4, 5, 6, 7]) '$line': 0,
              for (final int line in <int>[10, 11, 12, 13, 14]) '$line': 0,
              for (final int line in <int>[17, 18, 19, 20, 21]) '$line': 0,
              for (final int line in <int>[25, 26, 27, 28, 29]) '$line': 0,
            },
          },
        },
      );

      checkCrap(context);

      expect(
        context.findings.map((QualityFinding finding) => finding.message),
        <String>[
          'run has CRAP 42.0 (limit 30).',
          '<constructor> has CRAP 42.0 (limit 30).',
          'named has CRAP 42.0 (limit 30).',
          '<closure> has CRAP 42.0 (limit 30).',
        ],
      );
    });

    test('reports findings in source order and only for targets', () {
      const String source = '''
void first(int v) {
  if (v > 0) {}
  if (v > 1) {}
  if (v > 2) {}
  if (v > 3) {}
  if (v > 4) {}
}
void second(int v) {
  if (v > 0) {}
  if (v > 1) {}
  if (v > 2) {}
  if (v > 3) {}
  if (v > 4) {}
}
''';
      final QualityContext context = QualityContext(
        <String, String>{'lib/a.dart': source, 'lib/b.dart': source},
        targets: <String>{'lib/a.dart'},
        evidence: <String, Object?>{
          'lines': <String, Map<String, int>>{
            'lib/a.dart': <String, int>{
              for (int line = 2; line <= 6; line++) '$line': 0,
              for (int line = 9; line <= 13; line++) '$line': 0,
            },
          },
        },
      );

      checkCrap(context);

      expect(
        context.findings.map((QualityFinding finding) => finding.message),
        <String>[
          'first has CRAP 42.0 (limit 30).',
          'second has CRAP 42.0 (limit 30).',
        ],
      );
      expect(
        context.findings.every(
          (QualityFinding finding) => finding.path == 'lib/a.dart',
        ),
        isTrue,
      );
    });

    test('reports exact unavailable reasons for missing coverage', () {
      final QualityContext absent = QualityContext(<String, String>{
        'lib/service.dart': 'void run() {}',
      });
      checkCrap(absent);
      expect(
        absent.missing['crap'],
        'Coverage line evidence is missing or invalid.',
      );

      final QualityContext other = QualityContext(
        <String, String>{'lib/service.dart': 'void run() {}'},
        evidence: <String, Object?>{
          'lines': <String, Map<String, int>>{
            'lib/other.dart': <String, int>{'1': 1},
          },
        },
      );
      checkCrap(other);
      expect(
        other.missing['crap'],
        'Coverage is missing for lib/service.dart.',
      );

      expect(
        _crapReason(<String, Map<String, int>>{
          'lib/service.dart': <String, int>{},
        }),
        'Coverage line evidence is empty for lib/service.dart.',
      );
    });

    test('reports an uninstrumented callable with its exact reason', () {
      final QualityContext context = QualityContext(
        <String, String>{
          'lib/service.dart':
              'void covered() { print(1); }\n'
              'void uncovered() { print(2); }\n',
        },
        evidence: <String, Object?>{
          'lines': <String, Map<String, int>>{
            'lib/service.dart': <String, int>{'1': 1},
          },
        },
      );

      checkCrap(context);

      expect(context.findings, isEmpty);
      expect(
        context.missing['crap'],
        'Coverage is missing for a callable in lib/service.dart.',
      );
    });

    test('rejects malformed line evidence with the invalid reason', () {
      const String invalid = 'Coverage line evidence is invalid.';

      expect(_crapReason(<String, Object?>{'lib/service.dart': 'x'}), invalid);
      expect(
        _crapReason(<int, Object?>{
          1: <String, int>{'1': 1},
        }),
        invalid,
      );
      expect(
        _crapReason(<String, Object?>{
          'lib/service.dart': <String, int>{'abc': 1},
        }),
        invalid,
      );
      expect(
        _crapReason(<String, Object?>{
          'lib/service.dart': <String, int>{'0': 1},
        }),
        invalid,
      );
      expect(
        _crapReason(<String, Object?>{
          'lib/service.dart': <String, int>{'1': -1},
        }),
        invalid,
      );
      expect(
        _crapReason(<String, Object?>{
          'lib/service.dart': <String, Object?>{'1': 'x'},
        }),
        invalid,
      );
    });
  });
}
