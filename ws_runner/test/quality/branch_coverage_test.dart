import 'package:test/test.dart';
import 'package:ws_runner/src/quality/branch_coverage.dart';
import 'package:ws_runner/src/quality/context.dart';

void main() {
  group('branch coverage', () {
    test('reports changed executable branches below 90 percent', () {
      final QualityContext context = QualityContext(
        <String, String>{'pkg/lib/src/a.dart': 'void run() { if (true) {} }\n'},
        evidence: <String, Object?>{
          'branches': <String, Object?>{
            'pkg/lib/src/a.dart': <String, Object?>{
              '1': <int>[9, 1, 1, 1, 0],
            },
          },
          'changedLines': <String, Object?>{
            'pkg/lib/src/a.dart': <int>[1],
          },
        },
      );

      checkBranchCoverage(context);

      expect(context.findings, hasLength(1));
      expect(context.findings.single.path, 'pkg/lib/src/a.dart');
      expect(context.findings.single.line, 1);
      expect(context.findings.single.message, contains('80%'));
      expect(context.missing, isEmpty);
    });

    test('aggregates branch coverage across lines for the file', () {
      final QualityContext context = QualityContext(
        <String, String>{'pkg/lib/src/a.dart': 'void run() {}\n'},
        evidence: <String, Object?>{
          'branches': <String, Object?>{
            'pkg/lib/src/a.dart': <String, Object?>{
              '1': <int>[1, 1, 1, 1, 1, 1, 1, 1, 1, 0],
              '2': <int>[1],
            },
          },
        },
      );

      checkBranchCoverage(context);

      expect(context.findings, isEmpty);
      expect(context.missing, isEmpty);
    });

    test(
      'reports the first uncovered line when file coverage is below 90%',
      () {
        final QualityContext context = QualityContext(
          <String, String>{
            'pkg/lib/src/a.dart':
                'void first() {}\nvoid second() {}\nvoid third() {}',
          },
          evidence: <String, Object?>{
            'branches': <String, Object?>{
              'pkg/lib/src/a.dart': <String, Object?>{
                '3': <int>[0],
                '1': <int>[1, 1, 1, 1, 1, 1, 1, 1],
              },
            },
          },
        );

        checkBranchCoverage(context);

        expect(context.findings, hasLength(1));
        expect(context.findings.single.line, 3);
        expect(context.findings.single.message, contains('88%'));
      },
    );

    test('does not round below-threshold coverage up to 90 percent', () {
      final QualityContext context = QualityContext(
        <String, String>{'pkg/lib/src/a.dart': 'void run() {}\n'},
        evidence: <String, Object?>{
          'branches': <String, Object?>{
            'pkg/lib/src/a.dart': <String, Object?>{
              '1': <int>[
                ...List<int>.filled(899, 1),
                ...List<int>.filled(101, 0),
              ],
            },
          },
        },
      );

      checkBranchCoverage(context);

      expect(context.findings, hasLength(1));
      expect(context.findings.single.message, contains('89%'));
    });

    test('does not report branches at or above the threshold', () {
      final QualityContext context = QualityContext(
        <String, String>{'pkg/lib/src/a.dart': 'void run() {}\n'},
        evidence: <String, Object?>{
          'branches': <String, Object?>{
            'pkg/lib/src/a.dart': <String, Object?>{
              '1': <int>[1, 1, 1, 1, 1, 1, 1, 1, 1, 0],
            },
          },
        },
      );

      checkBranchCoverage(context);

      expect(context.findings, isEmpty);
      expect(context.missing, isEmpty);
    });

    test('restricts evaluation to changed lines when provided', () {
      final QualityContext context = QualityContext(
        <String, String>{'pkg/lib/src/a.dart': 'void run() {}\n'},
        evidence: <String, Object?>{
          'branches': <String, Object?>{
            'pkg/lib/src/a.dart': <String, Object?>{
              '1': <int>[0, 1],
              '2': <int>[0, 1],
            },
          },
          'changedLines': <String, Object?>{
            'pkg/lib/src/a.dart': <int>[2],
          },
        },
      );

      checkBranchCoverage(context);

      expect(context.findings, hasLength(1));
      expect(context.findings.single.line, 2);
    });

    test('treats empty branch maps as valid with no findings', () {
      final QualityContext context = QualityContext(
        <String, String>{'pkg/lib/src/a.dart': 'void run() {}\n'},
        evidence: <String, Object?>{
          'branches': <String, Object?>{
            'pkg/lib/src/a.dart': <String, Object?>{},
          },
        },
      );

      checkBranchCoverage(context);

      expect(context.findings, isEmpty);
      expect(context.missing, isEmpty);
    });

    test(
      'marks absent and invalid evidence unavailable instead of passing',
      () {
        for (final Map<String, Object?> evidence in <Map<String, Object?>>[
          <String, Object?>{},
          <String, Object?>{'branches': 'invalid'},
          <String, Object?>{
            'branches': <String, Object?>{
              'pkg/lib/src/a.dart': <String, Object?>{
                '1': <String>['bad'],
              },
            },
          },
        ]) {
          final QualityContext context = QualityContext(<String, String>{
            'pkg/lib/src/a.dart': 'void run() {}\n',
          }, evidence: evidence);

          checkBranchCoverage(context);

          expect(context.findings, isEmpty);
          expect(context.missing, contains('branch-coverage'));
        }
      },
    );

    test(
      'marks an absent source path unavailable even with empty branch data',
      () {
        final QualityContext context = QualityContext(
          <String, String>{'pkg/lib/src/a.dart': 'void run() {}\n'},
          evidence: <String, Object?>{'branches': <String, Object?>{}},
        );

        checkBranchCoverage(context);

        expect(context.findings, isEmpty);
        expect(context.missing, contains('branch-coverage'));
      },
    );

    test('rejects malformed instrumented line keys', () {
      final QualityContext context = QualityContext(
        <String, String>{'pkg/lib/src/a.dart': 'void run() {}\n'},
        evidence: <String, Object?>{
          'branches': <String, Object?>{
            'pkg/lib/src/a.dart': <String, Object?>{
              'not-a-line': <int>[1],
            },
          },
        },
      );

      checkBranchCoverage(context);

      expect(context.findings, isEmpty);
      expect(context.missing, contains('branch-coverage'));
    });

    test(
      'marks evidence missing for a source file absent from branch data',
      () {
        final QualityContext context = QualityContext(
          <String, String>{'pkg/lib/src/a.dart': 'void run() {}\n'},
          evidence: <String, Object?>{
            'branches': <String, Object?>{
              'pkg/lib/src/other.dart': <String, Object?>{
                '1': <int>[0, 1],
              },
            },
          },
        );

        checkBranchCoverage(context);

        expect(context.findings, isEmpty);
        expect(context.missing, contains('branch-coverage'));
      },
    );

    test('reports invalid changedLines evidence before evaluating files', () {
      for (final Object? rawChangedLines in <Object?>[
        null,
        'invalid',
        <String, Object?>{
          'pkg/lib/src/a.dart': <int>[0],
        },
        <String, Object?>{'pkg/lib/src/a.dart': 'invalid'},
      ]) {
        final QualityContext context = QualityContext(
          <String, String>{'pkg/lib/src/a.dart': 'void run() {}\n'},
          evidence: <String, Object?>{
            'branches': <String, Object?>{
              'pkg/lib/src/a.dart': <String, Object?>{
                '1': <int>[0],
              },
            },
            'changedLines': rawChangedLines,
          },
        );

        checkBranchCoverage(context);

        expect(context.findings, isEmpty, reason: '$rawChangedLines');
        expect(context.missing, <String, String>{
          'branch-coverage': 'Invalid changedLines evidence.',
        }, reason: '$rawChangedLines');
      }
    });

    test('rejects empty and negative branch hit lists', () {
      for (final List<int> hits in <List<int>>[
        <int>[],
        <int>[1, -1],
      ]) {
        final QualityContext context = QualityContext(
          <String, String>{'pkg/lib/src/a.dart': 'void run() {}\n'},
          evidence: <String, Object?>{
            'branches': <String, Object?>{
              'pkg/lib/src/a.dart': <String, Object?>{'1': hits},
            },
          },
        );

        checkBranchCoverage(context);

        expect(context.findings, isEmpty, reason: '$hits');
        expect(context.missing, <String, String>{
          'branch-coverage': 'Invalid branch hit counts.',
        }, reason: '$hits');
      }
    });

    test('rejects a non-map branch entry for a file', () {
      final QualityContext context = QualityContext(
        <String, String>{'pkg/lib/src/a.dart': 'void run() {}\n'},
        evidence: <String, Object?>{
          'branches': <String, Object?>{'pkg/lib/src/a.dart': 'invalid'},
        },
      );

      checkBranchCoverage(context);

      expect(context.findings, isEmpty);
      expect(context.missing, <String, String>{
        'branch-coverage': 'Invalid branches evidence.',
      });
    });

    test('skips a non-positive instrumented line and keeps the valid ones', () {
      final QualityContext context = QualityContext(
        <String, String>{'pkg/lib/src/a.dart': 'void run() {}\n'},
        evidence: <String, Object?>{
          'branches': <String, Object?>{
            'pkg/lib/src/a.dart': <String, Object?>{
              '0': <int>[0],
              '1': <int>[0],
            },
          },
        },
      );

      checkBranchCoverage(context);

      expect(context.missing, <String, String>{
        'branch-coverage': 'Invalid instrumented line in pkg/lib/src/a.dart.',
      });
      expect(context.findings, hasLength(1));
      expect(context.findings.single.line, 1);
      expect(
        context.findings.single.message,
        'Branch coverage 0% is below 90%.',
      );
    });

    test('skips files outside changedLines without requiring their data', () {
      final QualityContext context = QualityContext(
        <String, String>{
          'pkg/lib/src/a.dart': 'void run() {}\n',
          'pkg/lib/src/b.dart': 'void other() {}\n',
        },
        evidence: <String, Object?>{
          'branches': <String, Object?>{
            'pkg/lib/src/a.dart': <String, Object?>{
              '1': <int>[0],
            },
          },
          'changedLines': <String, Object?>{
            'pkg/lib/src/a.dart': <int>[1],
          },
        },
      );

      checkBranchCoverage(context);

      expect(context.findings, hasLength(1));
      expect(context.findings.single.path, 'pkg/lib/src/a.dart');
      expect(context.missing, isEmpty);
    });

    test('reports a changed file that has no branch data', () {
      final QualityContext context = QualityContext(
        <String, String>{'pkg/lib/src/a.dart': 'void run() {}\n'},
        evidence: <String, Object?>{
          'branches': <String, Object?>{},
          'changedLines': <String, Object?>{
            'pkg/lib/src/a.dart': <int>[1],
          },
        },
      );

      checkBranchCoverage(context);

      expect(context.findings, isEmpty);
      expect(context.missing, <String, String>{
        'branch-coverage': 'Missing branch data for pkg/lib/src/a.dart.',
      });
    });

    test('counts only changed lines toward the file percentage', () {
      final QualityContext context = QualityContext(
        <String, String>{'pkg/lib/src/a.dart': 'void run() {}\n'},
        evidence: <String, Object?>{
          'branches': <String, Object?>{
            'pkg/lib/src/a.dart': <String, Object?>{
              '1': <int>[1, 1, 1, 1, 1, 1, 1, 1, 1, 0],
              '2': <int>[0, 0, 0],
            },
          },
          'changedLines': <String, Object?>{
            'pkg/lib/src/a.dart': <int>[1],
          },
        },
      );

      checkBranchCoverage(context);

      expect(context.findings, isEmpty);
      expect(context.missing, isEmpty);
    });

    test('counts a line as covered when any hit count is positive', () {
      final QualityContext context = QualityContext(
        <String, String>{'pkg/lib/src/a.dart': 'void run() {}\n'},
        evidence: <String, Object?>{
          'branches': <String, Object?>{
            'pkg/lib/src/a.dart': <String, Object?>{
              '1': <int>[5, 0, 0],
            },
          },
        },
      );

      checkBranchCoverage(context);

      expect(context.findings, hasLength(1));
      expect(
        context.findings.single.message,
        'Branch coverage 33% is below 90%.',
      );
    });
  });
}
