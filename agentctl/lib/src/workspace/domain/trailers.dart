/// `Agent-*` git trailers: the orchestrator's only durable record of progress.
/// Every phase boundary is a commit carrying them, so the chain's state can be
/// rebuilt from `git log` alone — on any machine that can fetch the branch.
library;

const trailerPrefix = 'Agent-';

/// The co-author line every orchestrator commit ends with.
const trailer = 'Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>';

/// Keys in the order they are written. Nothing writes `Goal` any more; it
/// stays so the history of format-1 chains still parses.
const trailerKeys = [
  'Topic',
  'Chain',
  'Step',
  'Goal',
  'Phase',
  'Review',
  'Finding',
  'Attempt',
  'Rung',
  'Override',
];

/// Phases a commit can record. `human` is an operator's fix after a halt;
/// `deps` applies a step's `deps:` and `version:` before red;
/// `goal` and `review-pin` only appear in the history of older chains;
/// `review-defer` marks a review finding left to the reviewer.
const phases = {
  'plan',
  'start',
  'deps',
  'red',
  'red-fix',
  'amend',
  'green',
  'snap',
  'polish',
  'check-fix',
  'done',
  'goal',
  'chain-gate',
  'review-pin',
  'review-fix',
  'review-defer',
  'review',
  'wrapup',
  'human',
};

final _line = RegExp(r'^Agent-([A-Za-z]+):[ \t]*(.*?)\s*$', multiLine: true);

/// The `Agent-*` trailers in a commit message, keyed without the prefix.
Map<String, String> parseTrailers(String message) => {
  for (final m in _line.allMatches(message)) m[1]!: m[2]!,
};

/// `Agent-Key: value` lines for [values], in [trailerKeys] order, then any
/// other keys alphabetically. Empty values are dropped.
String renderTrailers(Map<String, String> values) {
  final keys = [
    ...trailerKeys.where(values.containsKey),
    ...(values.keys.where((k) => !trailerKeys.contains(k)).toList()..sort()),
  ];
  return [
    for (final k in keys)
      if (values[k]!.isNotEmpty) '$trailerPrefix$k: ${values[k]}',
  ].join('\n');
}

/// One commit of a chain branch with its trailers.
class TrailerCommit {
  const TrailerCommit(this.sha, this.subject, this.trailers, {this.time});

  final String sha;
  final String subject;
  final Map<String, String> trailers;
  final DateTime? time;

  String? get topic => trailers['Topic'];
  String? get chain => trailers['Chain'];
  String? get step => trailers['Step'];
  String? get phase => trailers['Phase'];
  String? get review => trailers['Review'];
  String? get finding => trailers['Finding'];

  bool get isAgent => trailers.isNotEmpty;

  @override
  String toString() => '${sha.substring(0, 8)} $subject';
}

/// Splits `git log --format=%H%x1f%s%x1f%B%x1e` output into commits; an
/// optional `%x1f%cI` before the `%x1e` gives a commit its time.
List<TrailerCommit> parseLog(String log) => [
  for (final record in log.split('\x1e'))
    if (record.trim().isNotEmpty)
      () {
        final parts = record.trim().split('\x1f');
        return TrailerCommit(
          parts[0].trim(),
          parts.length > 1 ? parts[1] : '',
          parseTrailers(parts.length > 2 ? parts[2] : ''),
          time: parts.length > 3
              ? DateTime.tryParse(parts[3].trim())?.toUtc()
              : null,
        );
      }(),
];
