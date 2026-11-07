import 'dart:io';

import 'package:test/test.dart';

const _files = [
  'lib/agentctl.dart',
  'lib/src/agents/presentation/probe_context.dart',
  'lib/src/core/di/chain_run_root.dart',
];

final _import = RegExp(r'''^import '([^']+)''');

void main() {
  for (final file in _files) {
    test('$file imports are sorted by path within each block', () {
      final blocks = <List<String>>[[]];
      for (final line in File(file).readAsLinesSync()) {
        final m = _import.firstMatch(line);
        if (m != null) {
          blocks.last.add(m.group(1)!);
        } else if (line.trim().isEmpty && blocks.last.isNotEmpty) {
          blocks.add([]);
        }
      }
      for (final block in blocks) {
        expect(block, [...block]..sort());
      }
    });
  }
}
