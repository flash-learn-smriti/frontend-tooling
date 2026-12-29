import 'dart:convert';

import 'package:test/test.dart';
import 'package:ws_runner/src/quality/benchmark_coverage.dart';
import 'package:ws_runner/src/quality/context.dart';

void main() {
  group('benchmark coverage', () {
    const String path = 'packages/core/lib/src/critical.dart';

    QualityContext contextWith(Map<String, Object?> evidence) => QualityContext(
      <String, String>{path: 'void criticalOperation() {}'},
      evidence: evidence,
    );

    Map<String, Object?> inventory({bool scales = true}) => <String, Object?>{
      'critical': <String, Object?>{
        path: <Map<String, Object?>>[
          <String, Object?>{
            'name': 'criticalOperation',
            'line': 1,
            'scales': scales,
          },
        ],
      },
    };

    Map<String, Object?> benchmark({
      List<int> sizes = const <int>[10, 100],
      bool deterministic = true,
      bool isolatedSetup = true,
      bool verified = true,
      String operation = 'criticalOperation',
      String name = 'critical-operation-benchmark',
    }) => <String, Object?>{
      'benchmarks': <String, Object?>{
        path: <Map<String, Object?>>[
          <String, Object?>{
            'operation': operation,
            'name': name,
            'sizes': sizes,
            'deterministic': deterministic,
            'isolatedSetup': isolatedSetup,
            'verified': verified,
          },
        ],
      },
    };

    test('accepts a valid reproducible named benchmark at distinct sizes', () {
      final QualityContext context = contextWith(<String, Object?>{
        ...inventory(),
        ...benchmark(),
      });
      checkBenchmarkCoverage(context);
      expect(context.findings, isEmpty);
      expect(context.missing, isEmpty);
    });

    test('marks a non-positive critical source line unavailable', () {
      final QualityContext context = contextWith(<String, Object?>{
        'critical': <String, Object?>{
          path: <Map<String, Object?>>[
            <String, Object?>{
              'name': 'criticalOperation',
              'line': 0,
              'scales': false,
            },
          ],
        },
        ...benchmark(sizes: <int>[10]),
      });

      checkBenchmarkCoverage(context);

      expect(context.findings, isEmpty);
      expect(context.missing, contains('benchmark-coverage'));
    });

    test('reports critical operation with no matching benchmark', () {
      final QualityContext context = contextWith(<String, Object?>{
        ...inventory(),
        ...benchmark(operation: 'otherOperation'),
      });
      checkBenchmarkCoverage(context);
      expect(context.findings, hasLength(1));
      expect(context.findings.single.path, path);
      expect(context.findings.single.message, contains('criticalOperation'));
    });

    test('requires two distinct sizes for a scaling operation', () {
      final QualityContext context = contextWith(<String, Object?>{
        ...inventory(),
        ...benchmark(sizes: <int>[10, 10]),
      });
      checkBenchmarkCoverage(context);
      expect(context.findings, hasLength(1));
    });

    test('marks negative benchmark sizes unavailable', () {
      final QualityContext context = contextWith(<String, Object?>{
        ...inventory(),
        ...benchmark(sizes: <int>[-1, 10]),
      });

      checkBenchmarkCoverage(context);

      expect(context.findings, isEmpty);
      expect(context.missing, contains('benchmark-coverage'));
    });

    test('one size is sufficient when operation does not scale', () {
      final QualityContext context = contextWith(<String, Object?>{
        ...inventory(scales: false),
        ...benchmark(sizes: <int>[10]),
      });
      checkBenchmarkCoverage(context);
      expect(context.findings, isEmpty);
    });

    for (final (String field, bool value) in <(String, bool)>[
      ('deterministic', false),
      ('isolatedSetup', false),
      ('verified', false),
    ]) {
      test('rejects benchmark with $field false', () {
        final Map<String, Object?> entry = <String, Object?>{
          'operation': 'criticalOperation',
          'name': 'critical-operation-benchmark',
          'sizes': <int>[10, 100],
          'deterministic': true,
          'isolatedSetup': true,
          'verified': true,
        };
        entry[field] = value;
        final QualityContext context = contextWith(<String, Object?>{
          ...inventory(),
          'benchmarks': <String, Object?>{
            path: <Map<String, Object?>>[entry],
          },
        });
        checkBenchmarkCoverage(context);
        expect(context.findings, hasLength(1));
      });
    }

    test('missing inventory or benchmark evidence is unavailable', () {
      for (final Map<String, Object?> evidence in <Map<String, Object?>>[
        <String, Object?>{},
        inventory(),
      ]) {
        final QualityContext context = contextWith(evidence);
        checkBenchmarkCoverage(context);
        expect(context.findings, isEmpty);
        expect(context.missing, isNotEmpty);
      }
    });

    test('malformed nested benchmark fields make evidence unavailable', () {
      final QualityContext context = contextWith(<String, Object?>{
        ...inventory(),
        'benchmarks': <String, Object?>{
          path: <Map<String, Object?>>[
            <String, Object?>{
              'operation': 'criticalOperation',
              'name': 'critical-operation-benchmark',
              'sizes': <Object?>[10, 'bad'],
              'deterministic': true,
              'isolatedSetup': true,
              'verified': true,
            },
          ],
        },
      });

      checkBenchmarkCoverage(context);

      expect(context.findings, isEmpty);
      expect(context.missing, contains('benchmark-coverage'));
    });

    test('explicitly empty inventory is accepted', () {
      final QualityContext context = contextWith(<String, Object?>{
        'critical': <String, Object?>{},
        'benchmarks': <String, Object?>{},
      });
      checkBenchmarkCoverage(context);
      expect(context.findings, isEmpty);
      expect(context.missing, isEmpty);
    });

    test('rejects a benchmark with a blank name', () {
      final QualityContext context = contextWith(<String, Object?>{
        ...inventory(),
        ...benchmark(name: '   '),
      });
      checkBenchmarkCoverage(context);
      expect(context.findings, hasLength(1));
      expect(context.findings.single.message, contains('criticalOperation'));
    });

    test('accepts evidence decoded from JSON with dynamic lists', () {
      final Object? decoded = jsonDecode(
        '{"critical":{"$path":[{"name":"criticalOperation",'
        '"line":1,"scales":true}]},"benchmarks":{"$path":[{'
        '"operation":"criticalOperation","name":"critical-operation",'
        '"sizes":[10,100],"deterministic":true,"isolatedSetup":true,'
        '"verified":true}]}}',
      );
      final QualityContext context = contextWith(
        decoded! as Map<String, Object?>,
      );
      checkBenchmarkCoverage(context);
      expect(context.findings, isEmpty);
      expect(context.missing, isEmpty);
    });

    test('invalid evidence is unavailable instead of throwing or passing', () {
      final QualityContext context = contextWith(<String, Object?>{
        'critical': 'bad inventory',
        'benchmarks': <String, Object?>{path: 'bad benchmarks'},
      });
      expect(() => checkBenchmarkCoverage(context), returnsNormally);
      expect(context.findings, isEmpty);
      expect(context.missing, isNotEmpty);
    });
  });
}
