import 'package:ws_runner/src/quality/context.dart';

const String _rule = 'benchmark-coverage';

void checkBenchmarkCoverage(QualityContext context) {
  final Object? rawCritical = context.evidence['critical'];
  final Object? rawBenchmarks = context.evidence['benchmarks'];
  if (rawCritical is! Map || rawBenchmarks is! Map) {
    context.unavailable(
      _rule,
      'critical inventory and benchmarks evidence are required',
    );
    return;
  }

  final Map<String, List<_Critical>> critical = <String, List<_Critical>>{};
  final Map<String, List<_Benchmark>> benchmarks = <String, List<_Benchmark>>{};
  try {
    for (final MapEntry<Object?, Object?> entry in rawCritical.entries) {
      if (entry.key is! String || entry.value is! List) {
        throw const FormatException();
      }
      final List<_Critical> records = <_Critical>[];
      for (final Object? item in (entry.value! as List<Object?>)) {
        if (item is! Map ||
            item['name'] is! String ||
            item['line'] is! int ||
            item['scales'] is! bool) {
          throw const FormatException();
        }
        records.add(
          _Critical(
            item['name']! as String,
            item['line']! as int,
            scales: item['scales']! as bool,
          ),
        );
      }
      critical[entry.key! as String] = records;
    }
    for (final MapEntry<Object?, Object?> entry in rawBenchmarks.entries) {
      if (entry.key is! String || entry.value is! List) {
        throw const FormatException();
      }
      final List<_Benchmark> records = <_Benchmark>[];
      for (final Object? item in (entry.value! as List<Object?>)) {
        if (item is! Map ||
            item['operation'] is! String ||
            item['name'] is! String ||
            item['sizes'] is! List ||
            item['deterministic'] is! bool ||
            item['isolatedSetup'] is! bool ||
            item['verified'] is! bool) {
          throw const FormatException();
        }
        final List<Object?> sizes = item['sizes']! as List<Object?>;
        if (sizes.any((Object? size) => size is! int)) {
          throw const FormatException();
        }
        records.add(
          _Benchmark(
            operation: item['operation']! as String,
            name: item['name']! as String,
            sizes: sizes.cast<int>().toSet(),
            deterministic: item['deterministic']! as bool,
            isolatedSetup: item['isolatedSetup']! as bool,
            verified: item['verified']! as bool,
          ),
        );
      }
      benchmarks[entry.key! as String] = records;
    }
  } on FormatException {
    context.unavailable(
      _rule,
      'critical inventory or benchmarks evidence is invalid',
    );
    return;
  }

  for (final MapEntry<String, List<_Critical>> entry in critical.entries) {
    final Map<String, List<_Benchmark>> byOperation =
        <String, List<_Benchmark>>{};
    for (final _Benchmark benchmark
        in benchmarks[entry.key] ?? <_Benchmark>[]) {
      byOperation
          .putIfAbsent(benchmark.operation, () => <_Benchmark>[])
          .add(benchmark);
    }
    for (final _Critical operation in entry.value) {
      final int requiredSizes = operation.scales ? 2 : 1;
      final bool covered = (byOperation[operation.name] ?? <_Benchmark>[]).any(
        (_Benchmark benchmark) =>
            benchmark.name.trim().isNotEmpty &&
            benchmark.sizes.length >= requiredSizes &&
            benchmark.deterministic &&
            benchmark.isolatedSetup &&
            benchmark.verified,
      );
      if (!covered) {
        context.report(
          _rule,
          entry.key,
          _lineOffset(context.sources[entry.key], operation.line),
          '${operation.name} lacks a valid reproducible named benchmark',
        );
      }
    }
  }
}

int _lineOffset(String? source, int line) {
  if (source == null || line <= 1) {
    return 0;
  }
  int offset = 0;
  for (int current = 1; current < line && offset < source.length; current++) {
    final int next = source.indexOf('\n', offset);
    if (next < 0) {
      return source.length;
    }
    offset = next + 1;
  }
  return offset;
}

class _Critical {
  const _Critical(this.name, this.line, {required this.scales});
  final String name;
  final int line;
  final bool scales;
}

class _Benchmark {
  const _Benchmark({
    required this.operation,
    required this.name,
    required this.sizes,
    required this.deterministic,
    required this.isolatedSetup,
    required this.verified,
  });
  final String operation;
  final String name;
  final Set<int> sizes;
  final bool deterministic;
  final bool isolatedSetup;
  final bool verified;
}
