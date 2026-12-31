import 'package:agentctl/src/gates/domain/bench_results.dart';
import 'package:test/test.dart';

void main() {
  test('several runs give medians and the spread between the runs', () {
    final Map<String, BenchMetrics> result = medianOfRuns(
      <Map<String, BenchMetrics>>[
        for (final double us in <double>[100, 130, 90])
          <String, BenchMetrics>{
            'sort': <String, double>{'us': us, 'us_spread_percent': 1},
          },
      ],
    );

    expect(result, <String, BenchMetrics>{
      'sort': <String, double>{'us': 100, 'us_spread_percent': 40},
    });
  });

  test('a baseline survives a round trip', () {
    final BenchBaseline read = BenchBaseline.fromJson(
      const BenchBaseline(
        runs: 3,
        machine: <String, String>{'cpu': 'x'},
        benchmarks: <String, BenchMetrics>{
          'sort': <String, double>{'us': 1.23456, 'instructions': 5000.4},
        },
      ).toJson(),
    );

    expect(read.runs, 3);
    expect(read.machine, <String, String>{'cpu': 'x'});
    expect(read.benchmarks, <String, BenchMetrics>{
      'sort': <String, double>{'us': 1.235, 'instructions': 5000},
    });
  });

  test('an old baseline of name and time is still read', () {
    final BenchBaseline read = BenchBaseline.fromJson(<String, Object?>{
      'sort': 12.5,
    });

    expect(read.benchmarks['sort'], <String, double>{'us': 12.5});
    expect(read.isFrom(<String, String>{'cpu': 'x'}), isTrue);
  });

  test('a baseline from another machine or SDK is told apart', () {
    const BenchBaseline baseline = BenchBaseline(
      machine: <String, String>{'cpu': 'x', 'flutter': '1'},
    );

    expect(
      baseline.isFrom(<String, String>{'cpu': 'x', 'flutter': '1'}),
      isTrue,
    );
    expect(
      baseline.isFrom(<String, String>{'cpu': 'x', 'flutter': '2'}),
      isFalse,
    );
  });

  test('flags a metric past its limit, unless its baseline spreads wider', () {
    Object? worse(BenchMetrics now, BenchMetrics before) =>
        benchRow('p', 'b', now, before)['worse'];

    expect(
      worse(
        <String, double>{'us': 126, 'instructions': 106, 'peak_rss_kb': 110},
        <String, double>{'us': 100, 'instructions': 100, 'peak_rss_kb': 100},
      ),
      <String>['us', 'instructions'],
    );
    expect(
      worse(
        <String, double>{'us': 126},
        <String, double>{'us': 100, 'us_spread_percent': 40},
      ),
      isEmpty,
    );
  });

  test('includes absolute baseline measurements in comparison rows', () {
    const BenchMetrics before = <String, double>{'us': 5, 'peak_rss_kb': 42};
    expect(
      benchRow('p', 'b', <String, double>{'us': 8}, before),
      containsPair('baseline_metrics', before),
    );
  });

  test('a benchmark without a baseline has no deltas', () {
    final Map<String, Object?> row = benchRow('p', 'b', <String, double>{
      'us': 5,
    }, null);

    expect(row['delta_percent'], isNull);
    expect(row['instructions_delta_percent'], isNull);
    expect(row['worse'], isEmpty);
  });
}
