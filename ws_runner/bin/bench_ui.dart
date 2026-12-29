import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:args/args.dart';

typedef _Json = Map<String, Object?>;
typedef _Metrics = Map<String, num>;

const String _latencyP50 = 'latency_p50_us';
const int _smoothFrameUs = 8000;

const Set<String> _latencyKeys = <String>{
  _latencyP50,
  'latency_p90_us',
  'latency_max_us',
};
const Set<String> _frameKeys = <String>{
  'ui_p50_us',
  'ui_p90_us',
  'ui_p99_us',
  'raster_p50_us',
  'raster_p90_us',
  'raster_p99_us',
  'over_budget_pct',
  'severe_frames',
  'longest_streak',
};

void main(List<String> arguments) {
  final ArgParser parser = ArgParser()
    ..addOption('input')
    ..addOption('baseline')
    ..addOption('device-state')
    ..addFlag('update', negatable: false)
    ..addFlag('pretty', negatable: false);
  try {
    final ArgResults args = parser.parse(arguments);
    File path(String key) {
      final String? value = args.option(key);
      if (value == null || value.isEmpty) {
        throw FormatException('Expected --$key <path>');
      }
      return File(value);
    }

    if (args.rest.isNotEmpty) {
      throw FormatException('Unexpected argument: ${args.rest.first}');
    }
    final File input = path('input');
    final File baseline = path('baseline');
    final Object? data = jsonDecode(input.readAsStringSync());
    if (data is! _Json) {
      throw const FormatException('Expected a benchmark object');
    }
    final Object? scenario = data['scenario'];
    final Object? environment = data['environment'];
    if (scenario is! String || scenario.trim().isEmpty) {
      throw const FormatException('Expected a nonempty scenario');
    }
    if (environment is! _Json || environment['mode'] != 'profile') {
      throw const FormatException('Expected a profile environment');
    }
    final double budget = _budget(environment);
    final (:_Metrics metrics, :List<int>? latencies, :List<int>? frames) =
        _measure(data, budget);
    final String? statePath = args.option('device-state');
    final _Json? deviceState = statePath == null
        ? null
        : _deviceState(File(statePath));
    final bool update = args.flag('update');
    final _Metrics? deltas = _compare(
      baseline,
      scenario,
      environment,
      metrics,
      update: update,
    );
    final _Json snapshot = <String, Object?>{
      'scenario': scenario,
      'environment': environment,
      'metrics': metrics,
      'device_state': ?deviceState,
    };
    if (update) {
      if (baseline.existsSync() &&
          FileSystemEntity.identicalSync(
            input.resolveSymbolicLinksSync(),
            baseline.resolveSymbolicLinksSync(),
          )) {
        throw const FormatException('Input and baseline must differ');
      }
      _writeBaseline(baseline, snapshot);
    }
    if (args.flag('pretty')) {
      _printTable(
        scenario,
        <String>[
          if (latencies != null) 'Latency samples: ${latencies.single}',
          if (frames != null)
            '${latencies == null ? 'Samples' : 'Frames'} per run: ${frames.join(', ')}',
          if (deviceState != null) ..._describeDevice(deviceState),
        ],
        metrics,
        deltas,
        updated: update,
      );
    } else {
      stdout.writeln(
        jsonEncode(<String, Object?>{
          ...snapshot,
          'sample_counts': latencies ?? frames,
          if (latencies != null) 'frame_counts': ?frames,
          'comparable': deltas != null,
          'deltas': ?deltas,
        }),
      );
    }
  } on FormatException catch (error) {
    stderr.writeln(error.message);
    exitCode = 64;
  } on FileSystemException catch (error) {
    stderr.writeln(error);
    exitCode = 1;
  }
}

double _budget(_Json environment) {
  for (final String key in const <String>[
    'device',
    'os',
    'viewport',
    'renderer',
    'fixture',
  ]) {
    final Object? value = environment[key];
    if (value is! String || value.trim().isEmpty) {
      throw FormatException('Expected a nonempty environment.$key');
    }
  }
  final Object? hz = environment['refresh_hz'];
  if (hz is! num || !hz.isFinite || hz <= 0) {
    throw const FormatException('Expected positive environment.refresh_hz');
  }
  return Duration.microsecondsPerSecond / hz;
}

({_Metrics metrics, List<int>? latencies, List<int>? frames}) _measure(
  _Json data,
  double budget,
) {
  final _Metrics metrics = <String, num>{};
  List<int>? latencies;
  List<int>? frames;
  if (data.containsKey('latency_us')) {
    final (_Metrics measured, List<int> counts) = _measureLatency(
      data['latency_us'],
    );
    metrics.addAll(measured);
    latencies = counts;
  }
  if (latencies == null || data.containsKey('runs')) {
    final (_Metrics measured, List<int> counts) = _measureFrames(
      data['runs'],
      budget,
    );
    if (latencies != null && latencies.single != counts.length) {
      throw const FormatException('Expected one run per latency_us sample');
    }
    metrics.addAll(measured);
    frames = counts;
  }
  final int runs = latencies?.single ?? frames!.length;
  if (_resourceSamples(data, 'cpu_us', runs) case final List<int> cpu) {
    metrics['cpu_p50_us'] = _nearestRank(cpu, 50);
    metrics['cpu_max_us'] = cpu.last;
  }
  if (_resourceSamples(data, 'rss_kb', runs) case final List<int> rss) {
    metrics['rss_max_kb'] = rss.last;
  }
  return (metrics: metrics, latencies: latencies, frames: frames);
}

List<int>? _resourceSamples(_Json data, String key, int runs) {
  if (!data.containsKey(key)) {
    return null;
  }
  final Object? samples = data[key];
  if (samples is! List<Object?> ||
      samples.length != runs ||
      samples.any((Object? sample) => sample is! int || sample <= 0)) {
    throw FormatException('Expected one positive integer per run in $key');
  }
  return samples.cast<int>().toList()..sort();
}

_Json _deviceState(File file) {
  final Object? state = jsonDecode(file.readAsStringSync());
  if (state is! _Json ||
      state['before'] is! _Json ||
      state['after'] is! _Json) {
    throw const FormatException('Expected before and after in device state');
  }
  return state;
}

List<String> _describeDevice(_Json state) {
  final List<_Json> readings = <_Json>[
    state['before']! as _Json,
    state['after']! as _Json,
  ];
  String describe(_Json reading) =>
      'battery ${reading['battery_pct'] ?? '?'}%, '
      '${reading['battery_temp_c'] ?? '?'} °C, '
      'thermal status ${reading['thermal_status'] ?? '?'}';
  return <String>[
    'Device before: ${describe(readings.first)}',
    'Device after: ${describe(readings.last)}',
    if (readings.any(
      (_Json reading) => switch (reading['thermal_status']) {
        final num status => status > 0,
        _ => false,
      },
    ))
      'Warning: the phone was throttling; let it cool and run again',
  ];
}

(_Metrics, List<int>) _measureLatency(Object? samples) {
  if (samples is! List<Object?> || samples.isEmpty) {
    throw const FormatException('Expected nonempty latency_us');
  }
  final List<int> latencies = <int>[];
  for (final Object? sample in samples) {
    if (sample is! int || sample <= 0) {
      throw const FormatException('Expected positive integers in latency_us');
    }
    latencies.add(sample);
  }
  latencies.sort();
  return (
    <String, num>{
      _latencyP50: _nearestRank(latencies, 50),
      'latency_p90_us': _nearestRank(latencies, 90),
      'latency_max_us': latencies.last,
    },
    <int>[latencies.length],
  );
}

(_Metrics, List<int>) _measureFrames(Object? runs, double budget) {
  if (runs is! List<Object?> || runs.isEmpty) {
    throw const FormatException('Expected nonempty runs');
  }
  final List<_Metrics> results = <_Metrics>[];
  final List<int> sampleCounts = <int>[];
  for (final Object? run in runs) {
    if (run is! List<Object?> || run.isEmpty) {
      throw const FormatException('Expected nonempty samples in every run');
    }
    results.add(_measureRun(run, budget));
    sampleCounts.add(run.length);
  }
  final _Metrics metrics = <String, num>{
    for (final String key in results.first.keys)
      key: _median(<num>[for (final _Metrics run in results) run[key]!]),
  };
  return (metrics, sampleCounts);
}

num _median(List<num> values) {
  values.sort();
  final int middle = values.length ~/ 2;
  if (values.length.isOdd) {
    return values[middle];
  }
  final num lower = values[middle - 1];
  return lower + (values[middle] - lower) / 2;
}

_Metrics _measureRun(List<Object?> run, double budget) {
  final List<num> ui = <num>[];
  final List<num> raster = <num>[];
  int over = 0;
  int overSmooth = 0;
  int severe = 0;
  int streak = 0;
  int longest = 0;
  for (final Object? sample in run) {
    if (sample case [final num uiUs, final num rasterUs]
        when uiUs.isFinite && uiUs >= 0 && rasterUs.isFinite && rasterUs >= 0) {
      ui.add(uiUs);
      raster.add(rasterUs);
      final num slower = max(uiUs, rasterUs);
      if (slower > _smoothFrameUs) {
        overSmooth++;
      }
      if (slower > budget) {
        over++;
        streak++;
        longest = max(longest, streak);
        if (slower > 2 * budget) {
          severe++;
        }
      } else {
        streak = 0;
      }
    } else {
      throw const FormatException('Expected nonnegative [ui_us, raster_us]');
    }
  }
  ui.sort();
  raster.sort();
  return <String, num>{
    for (final int p in const <int>[50, 90, 99])
      'ui_p${p}_us': _nearestRank(ui, p),
    'ui_max_us': ui.last,
    for (final int p in const <int>[50, 90, 99])
      'raster_p${p}_us': _nearestRank(raster, p),
    'raster_max_us': raster.last,
    'over_8ms_pct': 100 * overSmooth / run.length,
    'over_budget_pct': 100 * over / run.length,
    'severe_frames': severe,
    'longest_streak': longest,
  };
}

num _nearestRank(List<num> sorted, int percentile) =>
    sorted[(sorted.length * percentile - 1) ~/ 100];

_Metrics? _compare(
  File baseline,
  String scenario,
  _Json environment,
  _Metrics metrics, {
  required bool update,
}) {
  if (!baseline.existsSync()) {
    return null;
  }
  final Object? previous;
  try {
    previous = jsonDecode(baseline.readAsStringSync());
  } on FormatException {
    if (update) {
      throw const FormatException(
        'Cannot verify ownership of invalid baseline',
      );
    }
    return null;
  }
  final Object? previousEnvironment = previous is _Json
      ? previous['environment']
      : null;
  if (previous is! _Json ||
      previous['scenario'] != scenario ||
      previousEnvironment is! _Json ||
      previousEnvironment['device'] != environment['device']) {
    if (update) {
      throw const FormatException(
        'Baseline must match the scenario and device',
      );
    }
    return null;
  }
  final Object? old = previous['metrics'];
  if (update && (old is! _Json || !_canReplace(old, metrics))) {
    throw const FormatException('Baseline must match the expected metric keys');
  }
  if (old is! _Json ||
      old.containsKey(_latencyP50) != metrics.containsKey(_latencyP50) ||
      !_sameJson(previousEnvironment, environment)) {
    return null;
  }
  final _Metrics deltas = <String, num>{};
  for (final String key in metrics.keys) {
    final Object? value = old[key];
    if (value == null && !_requiredKeys(metrics).contains(key)) {
      continue;
    }
    if (value is! num || !value.isFinite || value < 0) {
      return null;
    }
    deltas[key] = metrics[key]! - value;
  }
  return deltas;
}

Set<String> _requiredKeys(_Metrics metrics) =>
    metrics.containsKey(_latencyP50) ? _latencyKeys : _frameKeys;

bool _canReplace(_Json old, _Metrics metrics) =>
    _requiredKeys(metrics).every(old.containsKey) &&
    old.keys.every(metrics.containsKey);

bool _sameJson(Object? a, Object? b) {
  if (a is _Json && b is _Json) {
    return a.length == b.length &&
        a.keys.every(
          (String key) => b.containsKey(key) && _sameJson(a[key], b[key]),
        );
  }
  if (a is List<Object?> && b is List<Object?>) {
    return a.length == b.length &&
        a.asMap().keys.every((int index) => _sameJson(a[index], b[index]));
  }
  return a == b;
}

void _writeBaseline(File baseline, _Json snapshot) {
  final String json = const JsonEncoder.withIndent('  ').convert(snapshot);
  baseline.parent.createSync(recursive: true);
  final File temp = File('${baseline.path}.tmp$pid')
    ..createSync(exclusive: true);
  try {
    temp
      ..writeAsStringSync('$json\n', flush: true)
      ..renameSync(baseline.path);
  } finally {
    if (temp.existsSync()) {
      temp.deleteSync();
    }
  }
}

void _printTable(
  String scenario,
  List<String> details,
  _Metrics metrics,
  _Metrics? deltas, {
  required bool updated,
}) {
  final String status = deltas == null ? 'not comparable' : 'comparable';
  stdout
    ..writeln('$scenario: $status${updated ? ' (baseline updated)' : ''}')
    ..writeAll(details.map((String line) => '$line\n'));
  void row(String name, String value, String delta) {
    stdout.writeln(
      '${name.padRight(18)} ${value.padLeft(12)} ${delta.padLeft(12)}',
    );
  }

  row('metric', 'current', 'delta');
  for (final String key in metrics.keys) {
    row(
      key,
      metrics[key]!.toStringAsFixed(2),
      deltas?[key]?.toStringAsFixed(2) ?? '-',
    );
  }
}
