library;

// quality-ignore: cohesion — TrailerCommit is a parsed git log record, and toString reads the sha and subject rather than the trailers.

const String trailerPrefix = 'Agent-';

const String trailer =
    'Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>';

const List<String> trailerKeys = <String>[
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

const Set<String> phases = <String>{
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
  'chain-lint',
  'platform-builds',
  'route-walk',
  'review-pin',
  'review-fix',
  'review-defer',
  'review',
  'wrapup',
  'human',
};

final RegExp _line = RegExp(
  r'^Agent-([A-Za-z]+):[ \t]*(.*?)\s*$',
  multiLine: true,
);

Map<String, String> parseTrailers(String message) => <String, String>{
  for (final RegExpMatch m in _line.allMatches(message)) m[1]!: m[2]!,
};

String renderTrailers(Map<String, String> values) {
  final List<String> keys = <String>[
    ...trailerKeys.where(values.containsKey),
    ...(values.keys.where((String k) => !trailerKeys.contains(k)).toList()
      ..sort()),
  ];
  return <String>[
    for (final String k in keys)
      if (values[k]!.isNotEmpty) '$trailerPrefix$k: ${values[k]}',
  ].join('\n');
}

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
  List<String> get findings => <String>[
    for (final String id in (trailers['Finding'] ?? '').split(','))
      if (id.trim().isNotEmpty) id.trim(),
  ];

  bool get isAgent => trailers.isNotEmpty;

  @override
  String toString() => '${sha.substring(0, 8)} $subject';
}

List<TrailerCommit> parseLog(String log) => <TrailerCommit>[
  for (final String record in log.split('\x1e'))
    if (record.trim().isNotEmpty)
      () {
        final List<String> parts = record.trim().split('\x1f');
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
