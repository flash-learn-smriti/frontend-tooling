import 'dart:convert';
import 'dart:math';

const String _prefix = 'BENCH ';

const String micros = 'us';
const String instructions = 'instructions';
const String peakRssKb = 'peak_rss_kb';

const Map<String, int> worsePercent = <String, int>{
  micros: 25,
  instructions: 5,
  peakRssKb: 25,
};

const List<String> _spreadOf = <String>[micros, instructions];

typedef BenchMetrics = Map<String, double>;

const String _spreadSuffix = '_spread_percent';

String _spreadKey(String metric) => '$metric$_spreadSuffix';

Map<String, BenchMetrics> parseBenchmarks(String stdout) {
  final Map<String, BenchMetrics> out = <String, BenchMetrics>{};
  for (final String line in const LineSplitter().convert(stdout)) {
    if (!line.startsWith('{')) {
      continue;
    }
    final Object? event;
    try {
      event = jsonDecode(line);
    } on FormatException {
      continue;
    }
    if (event is! Map || event['type'] != 'print') {
      continue;
    }
    final String message = '${event['message']}';
    if (!message.startsWith(_prefix)) {
      continue;
    }
    final Map<String, Object?> result =
        jsonDecode(message.substring(_prefix.length)) as Map<String, Object?>;
    out['${result['name']}'] = _metrics(result);
  }
  return out;
}

BenchMetrics _metrics(Map<String, Object?> json) => <String, double>{
  for (final MapEntry<String, Object?>(:String key, :Object? value)
      in json.entries)
    if (value is num) key: value.toDouble(),
};

Map<String, BenchMetrics> medianOfRuns(List<Map<String, BenchMetrics>> runs) {
  if (runs.length == 1) {
    return runs.single;
  }
  return <String, BenchMetrics>{
    for (final String name in <String>{
      for (final Map<String, BenchMetrics> run in runs) ...run.keys,
    })
      name: _median(<BenchMetrics>[
        for (final Map<String, BenchMetrics> run in runs) ?run[name],
      ]),
  };
}

BenchMetrics _median(List<BenchMetrics> runs) {
  final BenchMetrics out = <String, double>{};
  for (final String metric in <String>{
    for (final BenchMetrics run in runs)
      ...run.keys.where((String key) => !key.endsWith(_spreadSuffix)),
  }) {
    final List<double> sorted = <double>[
      for (final BenchMetrics run in runs) ?run[metric],
    ]..sort();
    out[metric] = sorted[sorted.length ~/ 2];
    if (_spreadOf.contains(metric) && out[metric]! > 0) {
      out[_spreadKey(metric)] =
          (sorted.last - sorted.first) / out[metric]! * 100;
    }
  }
  return out;
}

class BenchBaseline {
  const BenchBaseline({
    this.runs = 1,
    this.machine = const <String, String>{},
    this.benchmarks = const <String, BenchMetrics>{},
  });

  factory BenchBaseline.fromJson(Map<String, Object?> json) {
    final Object? benchmarks = json['benchmarks'];
    if (benchmarks is! Map<String, Object?>) {
      return BenchBaseline(
        benchmarks: <String, BenchMetrics>{
          for (final MapEntry<String, Object?>(:String key, :Object? value)
              in json.entries)
            if (value is num) key: <String, double>{micros: value.toDouble()},
        },
      );
    }
    return BenchBaseline(
      runs: json['runs'] as int? ?? 1,
      machine: <String, String>{
        for (final MapEntry<String, Object?>(:String key, :Object? value)
            in ((json['machine'] as Map<String, Object?>?) ??
                    const <String, Object?>{})
                .entries)
          key: '$value',
      },
      benchmarks: <String, BenchMetrics>{
        for (final MapEntry<String, Object?>(:String key, :Object? value)
            in benchmarks.entries)
          key: _metrics(value! as Map<String, Object?>),
      },
    );
  }

  final int runs;
  final Map<String, String> machine;
  final Map<String, BenchMetrics> benchmarks;

  Map<String, Object?> toJson() => <String, Object?>{
    'runs': runs,
    'machine': machine,
    'benchmarks': <String, Object?>{
      for (final MapEntry<String, BenchMetrics>(
            key: String name,
            value: BenchMetrics metrics,
          )
          in benchmarks.entries)
        name: <String, num>{
          for (final MapEntry<String, double>(:String key, :double value)
              in metrics.entries)
            key: _rounded(value),
        },
    },
  };

  bool isFrom(Map<String, String> other) =>
      machine.isEmpty ||
      <String>{
        ...machine.keys,
        ...other.keys,
      }.every((String key) => machine[key] == other[key]);
}

num _rounded(double value) =>
    value >= 1000 ? value.round() : double.parse(value.toStringAsFixed(3));

Map<String, Object?> benchRow(
  String package,
  String name,
  BenchMetrics now,
  BenchMetrics? before,
) {
  final Map<String, double?> deltas = <String, double?>{
    for (final String metric in worsePercent.keys)
      metric: _delta(now[metric], before?[metric]),
  };
  return <String, Object?>{
    'package': package,
    'name': name,
    'baseline_us': before?[micros],
    'baseline_metrics': ?before,
    'us': now[micros],
    'delta_percent': deltas[micros]?.round(),
    for (final String metric in <String>[instructions, peakRssKb])
      '${metric}_delta_percent': deltas[metric] == null
          ? null
          : double.parse(deltas[metric]!.toStringAsFixed(1)),
    'worse': <String>[
      for (final MapEntry<String, int>(key: String metric, value: int limit)
          in worsePercent.entries)
        if ((deltas[metric] ?? 0) >
            max(limit.toDouble(), before?[_spreadKey(metric)] ?? 0))
          metric,
    ],
    'metrics': now,
  };
}

double? _delta(double? now, double? before) =>
    now == null || before == null || before == 0
    ? null
    : (now - before) / before * 100;
