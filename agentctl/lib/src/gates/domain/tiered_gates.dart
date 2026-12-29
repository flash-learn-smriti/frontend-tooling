import 'dart:math' show max;

import 'package:agentctl/src/gates/domain/gates.dart';
import 'package:agentctl/src/workspace/domain/shell.dart';

/// Routes each gate to the sandbox or to the direct (unsandboxed) launcher, and
/// runs `chain-tests`: the sandboxed chain-gate without its static checks and
/// the remote tests, at the same time, merged into one verdict.
class TieredGates implements Gates {
  TieredGates({required this.sandboxed, required this.direct});

  final Gates sandboxed;
  final Gates direct;

  static const Set<String> _direct = <String>{
    'remote-tests',
    'platform-builds',
    'route-walk',
  };

  @override
  Future<GateOutcome> run(List<String> args, {bool device = false}) {
    final String name = args.first;
    if (_direct.contains(name)) {
      return direct.run(args, device: device);
    }
    if (name == 'chain-tests') {
      return _chainTests(args, device: device);
    }
    return sandboxed.run(args, device: device);
  }

  // ponytail: the remote snapshot is taken while the sandboxed leg may still be
  // writing files (coverage, reports); ignored paths are left out by git, so a
  // file the leg writes can reach the remote checkout.
  Future<GateOutcome> _chainTests(
    List<String> args, {
    required bool device,
  }) async {
    final List<String> rest = args.skip(1).toList();
    final List<GateOutcome> legs = await Future.wait(<Future<GateOutcome>>[
      sandboxed.run(<String>[
        'chain-gate',
        ...rest.where((String a) => a != '--no-cache'),
        '--skip-static',
        if (rest.contains('--no-cache')) '--no-cache',
      ], device: device),
      direct.run(<String>[
        'remote-tests',
        ...rest.where((String a) => !a.startsWith('--')),
      ], device: device),
    ]);
    return _merge(legs[0], legs[1]);
  }

  static GateOutcome _merge(GateOutcome chain, GateOutcome remote) {
    final List<String> errors = _legErrors(chain, remote);
    final Map<String, Object?> json = <String, Object?>{
      ...chain.json,
      'gate': 'chain-tests',
      'ok': chain.ok && remote.ok,
      'summary': _summary(chain, remote, errors),
      'checks': _union(chain.json['checks'], remote.json['checks']),
      'details': _union(chain.json['details'], remote.json['details']),
      if (_hasFailingPackages(chain, remote))
        'failing_packages': _union(
          chain.json['failing_packages'],
          remote.json['failing_packages'],
        ),
      if (errors.isNotEmpty) 'error': errors.join('\n'),
    }..remove('unreachable');
    final Object? remoteUnreachable = remote.json['unreachable'];
    if (remoteUnreachable is List<Object?> && remoteUnreachable.isNotEmpty) {
      json['unreachable'] = remoteUnreachable;
    }
    return GateOutcome(
      _exitCode(<int>[chain.exitCode, remote.exitCode]),
      json,
      '${chain.raw}\n${remote.raw}',
    );
  }

  static List<String> _legErrors(GateOutcome chain, GateOutcome remote) =>
      <String>[
        for (final GateOutcome leg in <GateOutcome>[chain, remote])
          if (leg.broken) (leg.json['error'] as String?) ?? tail(leg.raw, 5),
      ];

  static String _summary(
    GateOutcome chain,
    GateOutcome remote,
    List<String> errors,
  ) => <String>[
    if (chain.json['summary'] != null) '${chain.json['summary']}',
    if (remote.json['summary'] != null) '${remote.json['summary']}',
    for (final String e in errors) 'error: $e',
  ].join('; ');

  static bool _hasFailingPackages(GateOutcome chain, GateOutcome remote) =>
      chain.json['failing_packages'] != null ||
      remote.json['failing_packages'] != null;

  static int _exitCode(List<int> codes) {
    if (codes.contains(1)) {
      return 1;
    }
    if (codes.contains(ProcResult.timedOutCode)) {
      return ProcResult.timedOutCode;
    }
    return codes.reduce(max);
  }

  static Map<String, Object?> _union(Object? a, Object? b) => <String, Object?>{
    ..._entries(a),
    ..._entries(b),
  };

  static Map<String, Object?> _entries(Object? m) => m is Map
      ? <String, Object?>{
          for (final MapEntry<Object?, Object?> e in m.entries)
            '${e.key}': e.value,
        }
      : <String, Object?>{};
}
