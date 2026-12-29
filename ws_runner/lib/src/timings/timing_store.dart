import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:ws_runner/src/io/io_host_files.dart';
import 'package:ws_runner/src/workspace/host_files.dart';

/// Package name to wall-clock time, kept as a JSON object of seconds.
class TimingStore {
  TimingStore(this.path, {this.files = const IoHostFiles()});

  final String path;
  final HostFiles files;

  /// Empty when the file is missing or unreadable.
  Map<String, Duration> read() {
    try {
      final Object? json = jsonDecode(files.file(path).readAsStringSync());
      if (json is! Map) {
        return <String, Duration>{};
      }
      return <String, Duration>{
        for (final MapEntry<dynamic, dynamic> e in json.entries)
          if (e.value is num)
            e.key as String: Duration(
              microseconds: ((e.value as num) * 1000000).round(),
            ),
      };
    } on Object {
      return <String, Duration>{};
    }
  }

  /// Overwrites the [finished] entries and keeps every other one.
  void merge(Map<String, Duration> finished) {
    final String text = _encode(<String, Duration>{...read(), ...finished});
    final File file = files.file(path);
    files.directory(p.dirname(path)).createSync(recursive: true);
    file.writeAsStringSync(text);
  }
}

String _encode(Map<String, Duration> all) {
  final List<String> keys = all.keys.toList()..sort();
  final Map<String, double> out = <String, double>{
    for (final String k in keys)
      k: double.parse((all[k]!.inMilliseconds / 1000).toStringAsFixed(1)),
  };
  return '${const JsonEncoder.withIndent('  ').convert(out)}\n';
}
