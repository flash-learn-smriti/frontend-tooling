import 'dart:io';

import 'package:test/test.dart';

const List<String> _kFiles = <String>[
  'lib/agentctl.dart',
  'lib/src/agents/presentation/probe_context.dart',
  'lib/src/core/di/chain_run_root.dart',
];

final RegExp _kImport = RegExp('''^import '([^']+)''');

// lint-allow: smriti/test-mirror — import sort order across several lib files
void main() {
  for (final String file in _kFiles) {
    test('$file imports are sorted by path within each block', () {
      final List<List<String>> blocks = <List<String>>[<String>[]];
      for (final String line in File(file).readAsLinesSync()) {
        final RegExpMatch? m = _kImport.firstMatch(line);
        if (m != null) {
          blocks.last.add(m.group(1)!);
        } else if (line.trim().isEmpty && blocks.last.isNotEmpty) {
          blocks.add(<String>[]);
        }
      }
      for (final List<String> block in blocks) {
        expect(block, <String>[...block]..sort());
      }
    });
  }
}
