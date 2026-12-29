import 'package:ws_runner/src/quality/context.dart';

const String _rule = 'benchmark-coverage';

void checkBenchmarkCoverage(QualityContext context) {
  final Object? rawCritical = context.evidence['critical'];
  final Object? rawBenchmarks = context.evidence['benchmarks'];
  if (rawCritical is! Map<Object?, Object?> ||
      rawBenchmarks is! Map<Object?, Object?>) {
    context.unavailable(
      _rule,
      'critical inventory and benchmarks evidence are required',
    );
    return;
  }

  late final Map<String, List<_Critical>> critical;
  late final Map<String, List<_Benchmark>> benchmarks;
  try {
    critical = _decodeJobs(rawCritical, _decodeCritical);
    benchmarks = _decodeJobs(rawBenchmarks, _decodeBenchmark);
  } on FormatException {
    context.unavailable(
      _rule,
      'critical inventory or benchmarks evidence is invalid',
    );
    return;
  }

  final List<String> stale = critical.keys
      .where((String path) => !context.isSource(path))
      .toList();
  if (stale.isNotEmpty) {
    context.unavailable(
      _rule,
      'critical inventory names unknown sources: ${stale.join(', ')}',
    );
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

Map<String, List<T>> _decodeJobs<T>(
  Map<Object?, Object?> jobs,
  T Function(Object?) decodeRecord,
) {
  final Map<String, List<T>> decoded = <String, List<T>>{};
  for (final MapEntry<Object?, Object?> entry in jobs.entries) {
    if (entry.key is! String || entry.value is! List<Object?>) {
      throw const FormatException();
    }
    decoded[entry.key! as String] = (entry.value! as List<Object?>)
        .map(decodeRecord)
        .toList();
  }
  return decoded;
}

_Critical _decodeCritical(Object? raw) {
  if (raw
      case {
        'name': final String name,
        'line': final int line,
        'scales': final bool scales,
      }
      when line > 0) {
    return _Critical(name, line, scales: scales);
  }
  throw const FormatException();
}

bool _hasBenchmarkFields(Map<Object?, Object?> raw) =>
    raw['operation'] is String &&
    raw['name'] is String &&
    raw['sizes'] is List<Object?> &&
    raw['deterministic'] is bool &&
    raw['isolatedSetup'] is bool &&
    raw['verified'] is bool;

_Benchmark _decodeBenchmark(Object? raw) {
  if (raw is! Map<Object?, Object?> || !_hasBenchmarkFields(raw)) {
    throw const FormatException();
  }
  final List<Object?> sizes = raw['sizes']! as List<Object?>;
  if (sizes.any((Object? size) => size is! int || size < 0)) {
    throw const FormatException();
  }
  return _Benchmark(
    operation: raw['operation']! as String,
    name: raw['name']! as String,
    sizes: sizes.cast<int>().toSet(),
    deterministic: raw['deterministic']! as bool,
    isolatedSetup: raw['isolatedSetup']! as bool,
    verified: raw['verified']! as bool,
  );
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
