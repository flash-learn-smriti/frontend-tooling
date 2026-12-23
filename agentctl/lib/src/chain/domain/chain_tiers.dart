import 'package:agentctl/src/workspace/domain/platforms.dart';

const Set<String> chainRecheckSources = <String>{
  'chain-gate',
  'platform-builds',
  'route-walk',
};

const List<String> chainRecheckPhases = <String>[
  'chain-recheck-lint',
  'chain-recheck-tests',
];

/// The chain gate's tiers, in order, by commit phase. Without `platforms:` the
/// chain gate is the one `chain-gate` tier. `chain-gate` is also the tests
/// tier, so a chain committed before the tiers existed counts as lint-green.
List<String> chainTierPhases(
  PlatformsConfig? platforms, {
  bool recheck = false,
}) => platforms == null
    ? const <String>['chain-gate']
    : <String>[
        'chain-lint',
        'chain-gate',
        'platform-builds',
        'route-walk',
        if (recheck) ...chainRecheckPhases,
      ];

bool chainTierCommitted(String phase, bool Function(String) has) =>
    has(phase) || (phase == 'chain-lint' && has('chain-gate'));

bool chainRecheckNeeded(
  PlatformsConfig? platforms,
  bool Function(String) rungged,
) => platforms != null && chainRecheckSources.any(rungged);

bool chainTiersDone(
  PlatformsConfig? platforms,
  bool Function(String) has,
  bool Function(String) rungged,
) => chainTierPhases(
  platforms,
  recheck: chainRecheckNeeded(platforms, rungged),
).every((String p) => chainTierCommitted(p, has));
