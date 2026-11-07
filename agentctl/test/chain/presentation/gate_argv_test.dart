import 'dart:io';

import 'package:agentctl/src/core/dart_source.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

const _root = 'lib/src/chain/presentation';

const _passThrough = {
  'gates/gate_runner.dart',
  'agents/ladder.dart',
  'agents/ladder_attempt.dart',
};

final _argvLiteral = RegExp(
  r"\[\s*'(red|green|snap|polish|check|chain-gate|bench|quick|t)'\s*,",
);

final _asksForGate = RegExp(r'runGate\(|climb\([^;]*?\bgate:', dotAll: true);

final _generated = RegExp(r'\.(g|freezed)\.dart$');

Map<String, String> _sources() => {
  for (final f in Directory(_root).listSync(recursive: true))
    if (f is File && f.path.endsWith('.dart') && !_generated.hasMatch(f.path))
      p.posix.joinAll(p.split(p.relative(f.path, from: _root))): stripComments(
        f.readAsStringSync(),
      ),
};

void main() {
  test(
    'no chain presentation file writes a gate argv as a list literal (A8)',
    () {
      final sources = _sources();
      expect(sources, isNotEmpty);
      final offenders = [
        for (final e in sources.entries)
          if (_argvLiteral.hasMatch(e.value)) e.key,
      ];
      expect(offenders, isEmpty);
    },
  );

  test('every chain presentation file that runs or climbs a gate imports '
      'GateCall (A8)', () {
    final sources = _sources();
    final askers = [
      for (final e in sources.entries)
        if (!_passThrough.contains(e.key) && _asksForGate.hasMatch(e.value))
          e.key,
    ];
    expect(askers, isNotEmpty);
    final missing = [
      for (final f in askers)
        if (!sources[f]!.contains('gates/domain/entities/gate_call.dart')) f,
    ];
    expect(missing, isEmpty);
  });
}
