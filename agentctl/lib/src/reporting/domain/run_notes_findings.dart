part of 'run_notes.dart';

List<VerdictRow> confirmedFindingsIn(List<LedgerRow> rows) {
  final Map<(String, String), VerdictRow> latest =
      <(String, String), VerdictRow>{};
  for (final VerdictRow r in rows.whereType<VerdictRow>()) {
    latest[(r.stage, r.id)] = r;
  }
  return <VerdictRow>[
    for (final VerdictRow r in latest.values)
      if (!r.refuted) r,
  ];
}

String findingsByRuleTable(List<VerdictRow> confirmed) {
  if (confirmed.isEmpty) {
    return '_No confirmed finding._';
  }
  final Map<String, List<VerdictRow>> byRule = <String, List<VerdictRow>>{};
  for (final VerdictRow r in confirmed) {
    byRule
        .putIfAbsent(r.rule.isEmpty ? '(none)' : r.rule, () => <VerdictRow>[])
        .add(r);
  }
  final List<MapEntry<String, List<VerdictRow>>> groups =
      byRule.entries.toList()..sort((
        MapEntry<String, List<VerdictRow>> a,
        MapEntry<String, List<VerdictRow>> b,
      ) {
        final int byCount = b.value.length.compareTo(a.value.length);
        return byCount != 0 ? byCount : a.key.compareTo(b.key);
      });
  return <String>[
    '| Rule | Count | Findings |',
    '| --- | ---: | --- |',
    for (final MapEntry<String, List<VerdictRow>> g in groups)
      '| ${_cell(g.key)} | ${g.value.length} | ${_cell(g.value.map(_findingLabel).join('; '))} |',
  ].join('\n');
}

String ruleBugsTable(List<VerdictRow> confirmed) {
  final List<VerdictRow> bugs = <VerdictRow>[
    for (final VerdictRow r in confirmed)
      if (isShippedRule(r.rule)) r,
  ];
  return bugs.isEmpty
      ? '_No confirmed finding names a shipped rule._'
      : <String>[
          '| Rule | Finding | File | Title |',
          '| --- | --- | --- | --- |',
          for (final VerdictRow r in bugs)
            '| ${_cell(r.rule)} | ${r.id} | ${_cell(r.file)} | ${_cell(r.title)} |',
        ].join('\n');
}

String _findingLabel(VerdictRow r) =>
    '${r.id} ${r.category}: ${r.title} (${r.file})';
