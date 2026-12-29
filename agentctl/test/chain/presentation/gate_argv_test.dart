import 'dart:io';

import 'package:agentctl/src/core/dart_source.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

const String _kRoot = 'lib/src/chain/presentation';

const Set<String> _kPassThrough = <String>{
  'gates/gate_runner.dart',
  'agents/ladder.dart',
  'agents/ladder_attempt.dart',
  'agents/ladder_climb.dart',
};

final RegExp _kArgvLiteral = RegExp(
  r"\[\s*'(red|green|snap|polish|check|chain-gate|bench|quick|t)'\s*,",
);

final RegExp _kAsksForGate = RegExp(
  r'runGate\(|climb\([^;]*?\bgate:',
  dotAll: true,
);

final RegExp _kGenerated = RegExp(r'\.(g|freezed)\.dart$');

Map<String, String> _sources() => <String, String>{
  for (final FileSystemEntity f in Directory(_kRoot).listSync(recursive: true))
    if (f is File && f.path.endsWith('.dart') && !_kGenerated.hasMatch(f.path))
      p.posix.joinAll(p.split(p.relative(f.path, from: _kRoot))): stripComments(
        f.readAsStringSync(),
      ),
};

// lint-allow: smriti/test-mirror — scans every presentation source file as a whole, so no one file owns it
void main() {
  test(
    'no chain presentation file writes a gate argv as a list literal (A8)',
    () {
      final Map<String, String> sources = _sources();
      expect(sources, isNotEmpty);
      final List<String> offenders = <String>[
        for (final MapEntry<String, String> e in sources.entries)
          if (_kArgvLiteral.hasMatch(e.value)) e.key,
      ];
      expect(offenders, isEmpty);
    },
  );

  test('every chain presentation file that runs or climbs a gate imports '
      'GateCall (A8)', () {
    final Map<String, String> sources = _sources();
    final List<String> askers = <String>[
      for (final MapEntry<String, String> e in sources.entries)
        if (!_kPassThrough.contains(e.key) && _kAsksForGate.hasMatch(e.value))
          e.key,
    ];
    expect(askers, isNotEmpty);
    final List<String> missing = <String>[
      for (final String f in askers)
        if (!sources[f]!.contains('gates/domain/entities/gate_call.dart')) f,
    ];
    expect(missing, isEmpty);
  });
}
