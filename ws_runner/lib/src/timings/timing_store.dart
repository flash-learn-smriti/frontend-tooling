import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

/// Package name to wall-clock time, kept as a JSON object of seconds.
class TimingStore {
  TimingStore(this.path);

  final String path;

  /// Empty when the file is missing or unreadable.
  Map<String, Duration> read() {
    try {
      final json = jsonDecode(File(path).readAsStringSync());
      if (json is! Map) return {};
      return {
        for (final e in json.entries)
          if (e.value is num)
            e.key as String: Duration(
              microseconds: ((e.value as num) * 1000000).round(),
            ),
      };
    } on Object {
      return {};
    }
  }

  /// Overwrites the [finished] entries and keeps every other one.
  void merge(Map<String, Duration> finished) {
    final all = {...read(), ...finished};
    final keys = all.keys.toList()..sort();
    final out = {
      for (final k in keys)
        k: double.parse((all[k]!.inMilliseconds / 1000).toStringAsFixed(1)),
    };
    final file = File(path);
    Directory(p.dirname(path)).createSync(recursive: true);
    file.writeAsStringSync(
      '${const JsonEncoder.withIndent('  ').convert(out)}\n',
    );
  }
}
