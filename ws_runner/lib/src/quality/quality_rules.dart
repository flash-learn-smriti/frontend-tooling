/// The id of the directive and of the findings it produces.
const String qualityIgnoreId = 'quality-ignore';

/// A comment body that starts a directive: the id, not a longer word.
const String qualityIgnorePattern = r'quality-ignore(?![\w-])';

/// Every rule `ws quality` runs, by id. `--list` prints exactly these.
const Set<String> qualityRuleIds = <String>{
  'benchmark-coverage',
  'boolean-complexity',
  'branch-coverage',
  'cognitive-complexity',
  'cohesion',
  'computational-isolation',
  'crap',
  'cyclomatic-complexity',
  'dead-code',
  'dependency-cycles',
  'dependency-fan-out',
  'duplication',
  'hidden-dependencies',
  'inheritance-depth',
  'mutation-score',
  'nesting-depth',
  'parameter-count',
  'weighted-methods',
  'widget-complexity',
};

/// Rules that read the whole workspace, not only the targets.
const Set<String> crossFileQualityRules = <String>{
  'dependency-cycles',
  'duplication',
  'weighted-methods',
  'cohesion',
  'dependency-fan-out',
  'inheritance-depth',
  'hidden-dependencies',
};

/// Rules whose findings fail the run without `--fatal-warnings`. Findings of
/// [qualityIgnoreId] always fail it.
const Set<String> hardQualityRules = <String>{
  'cyclomatic-complexity',
  'cognitive-complexity',
  'nesting-depth',
  'boolean-complexity',
  'dead-code',
  'dependency-cycles',
  'duplication',
  'hidden-dependencies',
  'crap',
  'branch-coverage',
  'mutation-score',
  'benchmark-coverage',
  qualityIgnoreId,
};

/// Rules that report a class in a library file, or in one of its parts when
/// `--file` selects the part: an ignore in the library covers its parts too.
const Set<String> libraryQualityRules = <String>{
  'cohesion',
  'dependency-fan-out',
  'weighted-methods',
};

/// Rules that need external evidence, so a run without it cannot tell that an
/// ignore silences nothing.
const Set<String> evidenceQualityRules = <String>{
  'benchmark-coverage',
  'branch-coverage',
  'crap',
  'duplication',
  'mutation-score',
};
