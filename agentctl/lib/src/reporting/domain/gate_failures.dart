final RegExp _violation = RegExp(r'^(\S+?):(\d+) (\S+?): ');

String? gateFailuresNote(String topic, List<Map<String, Object?>> reports) {
  final List<Map<String, Object?>> failed =
      <Map<String, Object?>>[
        for (final Map<String, Object?> r in reports)
          if (r['ok'] == false) r,
      ]..sort(
        (Map<String, Object?> a, Map<String, Object?> b) =>
            '${a['gate']}'.compareTo('${b['gate']}'),
      );
  if (failed.isEmpty) {
    return null;
  }
  return <String>[
    '---',
    'tags: [gate-failures]',
    'topic: $topic',
    '---',
    '# Gate failures of $topic',
    '',
    'The last failing report of each gate, kept when the feature finished.',
    '',
    '| Gate | Key | Rule ids | Files | Summary |',
    '| --- | --- | --- | --- | --- |',
    for (final Map<String, Object?> r in failed) _row(r),
    '',
  ].join('\n');
}

String _row(Map<String, Object?> report) {
  final Set<String> rules = <String>{};
  final Set<String> files = <String>{};
  final Object? custom = report['custom_lint'];
  if (custom is List) {
    for (final Object? c in custom) {
      final RegExpMatch? m = _violation.firstMatch('$c');
      if (m != null) {
        files.add('${m[1]}:${m[2]}');
        rules.add(m[3]!);
      }
    }
  }
  final Object? diagnostics = report['diagnostics'];
  if (diagnostics is List) {
    for (final Object? d in diagnostics) {
      final List<String> parts = '$d'.split(' ');
      if (parts.length >= 3) {
        rules.add(parts[1]);
        files.add(parts[2]);
      }
    }
  }
  String cell(Object? v) => '$v'.replaceAll('|', r'\|').replaceAll('\n', ' ');
  return '| ${cell(report['gate'])} | ${cell(report['key'] ?? '')} '
      '| ${cell(rules.join(', '))} | ${cell(files.join(', '))} '
      '| ${cell(report['summary'] ?? '')} |';
}
