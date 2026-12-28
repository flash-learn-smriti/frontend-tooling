import 'package:test/test.dart';
import 'package:ws_runner/src/quality/context.dart';
import 'package:ws_runner/src/quality/mutation_score.dart';

void main() {
  test('flags a file below the 80 percent mutation threshold', () {
    final QualityContext context = QualityContext(
      <String, String>{'lib/a.dart': ''},
      evidence: <String, Object?>{
        'mutations': <String, Object?>{
          'lib/a.dart': <String, Object?>{'killed': 3, 'survived': 2},
        },
      },
    );

    checkMutationScore(context);

    expect(context.findings, hasLength(1));
    expect(context.findings.single.path, 'lib/a.dart');
    expect(context.findings.single.message, contains('60%'));
  });

  test('does not flag exactly 80 percent and excludes optional counts', () {
    final QualityContext context = QualityContext(
      <String, String>{'lib/a.dart': ''},
      evidence: <String, Object?>{
        'mutations': <String, Object?>{
          'lib/a.dart': <String, Object?>{
            'killed': 4,
            'survived': 1,
            'equivalent': 5,
            'invalid': 3,
          },
        },
      },
    );

    checkMutationScore(context);

    expect(context.findings, isEmpty);
    expect(context.missing, isEmpty);
  });

  test('reports unavailable when evidence is absent', () {
    final QualityContext context = QualityContext(<String, String>{
      'lib/a.dart': '',
    });

    checkMutationScore(context);

    expect(context.findings, isEmpty);
    expect(context.missing, contains('mutation-score'));
  });

  test('reports unavailable for invalid counts and no eligible mutants', () {
    final QualityContext context = QualityContext(
      <String, String>{'lib/a.dart': '', 'lib/b.dart': ''},
      evidence: <String, Object?>{
        'mutations': <String, Object?>{
          'lib/a.dart': <String, Object?>{'killed': -1, 'survived': 4},
          'lib/b.dart': <String, Object?>{'killed': 0, 'survived': 0},
        },
      },
    );

    checkMutationScore(context);

    expect(context.findings, isEmpty);
    expect(context.missing, contains('mutation-score'));
  });

  test(
    'reports unavailable for malformed optional equivalent and invalid counts',
    () {
      for (final Map<String, Object?> optionalCounts in <Map<String, Object?>>[
        <String, Object?>{'equivalent': '2'},
        <String, Object?>{'equivalent': -1},
        <String, Object?>{'equivalent': null},
        <String, Object?>{'invalid': '2'},
        <String, Object?>{'invalid': -1},
        <String, Object?>{'invalid': null},
      ]) {
        final QualityContext context = QualityContext(
          <String, String>{'lib/a.dart': ''},
          evidence: <String, Object?>{
            'mutations': <String, Object?>{
              'lib/a.dart': <String, Object?>{
                'killed': 4,
                'survived': 1,
                ...optionalCounts,
              },
            },
          },
        );

        checkMutationScore(context);

        expect(context.findings, isEmpty, reason: '$optionalCounts');
        expect(
          context.missing,
          contains('mutation-score'),
          reason: '$optionalCounts',
        );
      }
    },
  );

  test(
    'reports unavailable for string, negative, and null required counts',
    () {
      for (final Map<String, Object?> counts in <Map<String, Object?>>[
        <String, Object?>{'killed': '4', 'survived': 1},
        <String, Object?>{'killed': 4, 'survived': '1'},
        <String, Object?>{'killed': -1, 'survived': 4},
        <String, Object?>{'killed': 4, 'survived': -1},
        <String, Object?>{'killed': null, 'survived': 4},
        <String, Object?>{'killed': 4, 'survived': null},
      ]) {
        final QualityContext context = QualityContext(
          <String, String>{'lib/a.dart': ''},
          evidence: <String, Object?>{
            'mutations': <String, Object?>{'lib/a.dart': counts},
          },
        );

        checkMutationScore(context);

        expect(context.findings, isEmpty, reason: '$counts');
        expect(context.missing, contains('mutation-score'), reason: '$counts');
      }
    },
  );

  test('reports unavailable for incomplete per-file evidence', () {
    final QualityContext context = QualityContext(
      <String, String>{'lib/a.dart': ''},
      evidence: <String, Object?>{
        'mutations': <String, Object?>{
          'lib/a.dart': <String, Object?>{'killed': 4},
        },
      },
    );

    checkMutationScore(context);

    expect(context.findings, isEmpty);
    expect(context.missing, contains('mutation-score'));
  });
}
