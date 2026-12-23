import 'package:agentctl/src/workspace/domain/platforms.dart';

/// The chain gate's tiers, in order, by commit phase. Without `platforms:` the
/// chain gate is the one `chain-gate` tier. `chain-gate` is also the tests
/// tier, so a chain committed before the tiers existed counts as lint-green.
List<String> chainTierPhases(PlatformsConfig? platforms) => platforms == null
    ? const <String>['chain-gate']
    : const <String>[
        'chain-lint',
        'chain-gate',
        'platform-builds',
        'route-walk',
      ];

bool chainTierCommitted(String phase, bool Function(String) has) =>
    has(phase) || (phase == 'chain-lint' && has('chain-gate'));

bool chainTiersDone(PlatformsConfig? platforms, bool Function(String) has) =>
    chainTierPhases(platforms).every((String p) => chainTierCommitted(p, has));
