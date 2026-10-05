/// Chain and feature PR bodies. Structure and facts come from trailers, the
/// ledger and review state; only the narrative paragraph is written by Haiku.
library;

import '../spec.dart';
import '../workspace.dart';
import 'ledger.dart';
import 'run_chain.dart' show ReviewState, titleOfChain;
import 'run_stats.dart';
import 'templates.dart';
import 'trailers.dart';

String renderChainPr({
  required Templates templates,
  required String topic,
  required Chain chain,
  required String status,
  required List<TrailerCommit> commits,
  required Ledger ledger,
  required Map<String, Object?> disputes,
  required Map<String, ReviewState> reviews,
  required int? chainIssue,
  required int? featureIssue,
  required String featureBranch,
  required String narrative,
  String stack = '',
  String lessons = '',
  List<String> goldens = const [],
  Map<String, Object?>? bench,
  required DateTime started,
  required DateTime now,
}) {
  final records = ledger.read();
  bool done(String phase, {String? step}) => commits.any(
    (c) =>
        c.chain == chain.tag &&
        c.phase == phase &&
        (step == null || c.step == step),
  );
  String rungs(String step) {
    final parts = [
      for (final phase in ['red', 'green', 'snap', 'polish'])
        for (final c in commits.where(
          (c) => c.step == step && c.phase == phase,
        ))
          '$phase ${c.trailers['Rung'] == null ? '(no agent)' : 'r${c.trailers['Rung']}'}',
    ];
    return parts.isEmpty ? '' : ' · ${parts.join(' · ')}';
  }

  final checklist = [
    for (final s in chain.steps)
      '- [${done('done', step: s.id) ? 'x' : ' '}] ${s.id} ${s.title}'
          '${rungs(s.id)}',
    '- [${done('chain-gate') ? 'x' : ' '}] chain gate',
    for (final stage in ['spec', 'quality'])
      '- [${commits.any((c) => c.phase == 'review' && c.review == stage) ? 'x' : ' '}] '
          '$stage review',
  ].join('\n');

  final chainGate = records
      .where(
        (r) => r['kind'] == 'gate' && '${r['gate']}'.startsWith('chain-gate '),
      )
      .lastOrNull;
  final gates = chainGate == null
      ? '_No workspace gate has run yet._'
      : '- chain: ${chainGate['ok'] == true ? '✅' : '❌'} ${chainGate['summary']}';

  final review = reviews.isEmpty
      ? '_Not reviewed yet._'
      : [
          for (final e in reviews.entries) ...[
            '**${e.key == 'spec' ? 'Spec compliance' : 'Code quality'}:** '
                '${e.value.confirmed.length} confirmed, '
                '${e.value.findings.length - e.value.confirmed.length} refuted.',
            for (final f in e.value.findings)
              '- ${f.refuted ? '~~' : ''}${f.id} ${f.category}: ${f.title}'
                  '${f.refuted ? '~~ (refuted)' : ''}'
                  '${f.deferred ? ' (deferred)' : ''}',
          ],
        ].join('\n');

  final deferred = [
    for (final e in reviews.values)
      for (final f in e.deferred) f,
  ];
  final deferredText = deferred.isEmpty
      ? '_None._'
      : [
          'The agent could not fix these; they are open comments on this PR.',
          '',
          '| Finding | Title | File | Reason |',
          '| --- | --- | --- | --- |',
          for (final f in deferred)
            '| ${f.id} | ${_cell(f.title)} | `${f.file}:${f.line}` | '
                '${_cell(f.deferReason)} |',
        ].join('\n');

  final rulings = disputes.isEmpty
      ? '_None._'
      : [
          for (final e in disputes.entries)
            for (final d in (e.value! as List).cast<Map<String, Object?>>())
              '- ${e.key}: **${(d['ruling'] as Map?)?['verdict']}** — '
                  '${(d['ruling'] as Map?)?['reasoning']}',
        ].join('\n');

  final overrides = [
    for (final r in records)
      if (r['kind'] == 'override') '- `${r['key']}`: ${r['reason']}',
  ];
  final overridesText = overrides.isEmpty
      ? '_None._'
      : [
          '⚠️ A human replaced these gate verdicts. The work behind them was '
              'not judged by the gate: review it harder.',
          ...overrides,
        ].join('\n');

  final lessonsText = lessons.isNotEmpty
      ? lessons
      : commits.any((c) => c.phase == 'wrapup')
      ? '_See the wrap-up commit._'
      : '';

  final goldensText = goldens.isEmpty
      ? '_No golden changed._'
      : [
          'Review these in **Files changed** (swipe / onion skin). '
              'Merging accepts them.',
          for (final g in goldens) '- $g',
        ].join('\n');

  return templates.render('chain-pr', {
    'chain': chain.tag,
    'topic': topic,
    'closes': chainIssue == null
        ? 'tracked in its sub-issue'
        : 'Closes #$chainIssue',
    'stack': stack.isEmpty ? 'Targets `$featureBranch`' : stack,
    'issue': featureIssue == null ? 'the feature issue' : '#$featureIssue',
    'status': status,
    'narrative': narrative,
    'checklist': checklist,
    'gates': gates,
    'review': review,
    'deferred': deferredText,
    'rulings': rulings,
    'overrides': overridesText,
    'goldens': goldensText,
    'bench': benchReport(bench),
    'cost': costReport(templates, ledger, started, now),
    'lessons': lessonsText,
    'feature_branch': featureBranch,
  });
}

/// [text] on one table row.
String _cell(String text) => text.replaceAll('\n', ' ').replaceAll('|', r'\|');

/// The bench gate's rows as a table. Report-only: nothing here gates.
String benchReport(Map<String, Object?>? bench) {
  if (bench == null) return '_Benchmarks have not run yet._';
  final rows = ((bench['rows'] as List?) ?? const [])
      .cast<Map<String, Object?>>();
  final failed = ((bench['failed'] as List?) ?? const []).cast<String>();
  String us(Object? v) => v == null ? '—' : (v as num).toStringAsFixed(1);
  return [
    if (rows.isEmpty) '_No benchmark in the workspace._',
    if (rows.isNotEmpty) ...[
      '| Package | Benchmark | Baseline µs | Now µs | Δ |',
      '| --- | --- | ---: | ---: | ---: |',
      for (final r in rows)
        '| ${r['package']} | ${r['name']} | ${us(r['baseline_us'])} | '
            '${us(r['us'])} | ${r['delta_percent'] == null ? 'new' : '${r['delta_percent']} %'} |',
      '',
      '_Median of 7 timed batches on the machine that ran the chain. '
          'Report-only; the baseline changes only through '
          '`just bench-baseline`._',
    ],
    if (failed.isNotEmpty)
      '⚠️ Benchmarks failed to run in: ${failed.join(', ')}',
  ].join('\n');
}

String costReport(
  Templates templates,
  Ledger ledger,
  DateTime started,
  DateTime now,
) {
  final runs = ledger.agentRuns.toList();
  if (runs.isEmpty) return '_No agent has run yet._';
  final rows = <String, (int, double)>{};
  final split = <String, Usage>{};
  // Runs, API calls and the largest context of one call, per row: whether
  // the context or the turn count drove its tokens.
  final shape = <String, (int, int, int)>{};
  final byRole = <String, (int, double)>{};
  for (final r in runs) {
    final tokens = ((r['usage']! as Map)['total'] as num).toInt();
    final cost = (r['cost_usd'] as num?)?.toDouble() ?? 0;
    final key = '${r['key']}|${r['role']}|${r['rung']}';
    final prev = rows[key] ?? (0, 0.0);
    rows[key] = (prev.$1 + tokens, prev.$2 + cost);
    split[key] =
        (split[key] ?? const Usage()) +
        Usage.fromJson((r['usage']! as Map).cast<String, Object?>());
    final calls = (r['calls'] as num?)?.toInt() ?? 0;
    final peak = ((r['context'] as Map?)?['peak'] as num?)?.toInt() ?? 0;
    final s = shape[key] ?? (0, 0, 0);
    shape[key] = (s.$1 + 1, s.$2 + calls, peak > s.$3 ? peak : s.$3);
    final role = byRole['${r['role']}'] ?? (0, 0.0);
    byRole['${r['role']}'] = (role.$1 + tokens, role.$2 + cost);
  }
  String money(double d) => '\$${d.toStringAsFixed(2)}';
  String k(int n) => n >= 1000000
      ? '${(n / 1000000).toStringAsFixed(2)}M'
      : '${(n / 1000).toStringAsFixed(1)}k';
  final table = [
    for (final e in rows.entries)
      () {
        final [key, role, rung] = e.key.split('|');
        final slash = key.indexOf('/');
        final unit = slash < 0 ? key : key.substring(0, slash);
        final phase = slash < 0 ? '' : key.substring(slash + 1);
        final (n, calls, peak) = shape[e.key]!;
        final u = split[e.key]!;
        return '| $unit | $phase | $role | ${rung == '0' ? '—' : rung} | '
            '$n | ${calls == 0 ? '—' : calls} | ${peak == 0 ? '—' : k(peak)} | '
            '${k(e.value.$1)} | ${k(u.input)} / ${k(u.output)} / '
            '${k(u.cacheRead + u.cacheWrite)} | ${money(e.value.$2)} |';
      }(),
  ].join('\n');
  final times = runTimes(ledger.read(), now: now);
  String dur(Duration d) => '${d.inHours}h ${d.inMinutes.remainder(60)}m';
  // A ledger from before run records: the clock of this run is all there is.
  final active = times.runs == 0 ? now.difference(started) : times.active;
  return templates.render('cost-report', {
    'rows': table,
    'by_role': [
      for (final e in byRole.entries)
        '${e.key} ${k(e.value.$1)} (${money(e.value.$2)})',
    ].join(' · '),
    'tokens': k(ledger.usage.total),
    'cost': money(ledger.costUsd),
    'agents': '${runs.length}',
    'active': times.runs == 0 ? '${dur(active)} (this run)' : dur(active),
    'halted': dur(times.halted),
    'slept': dur(times.slept),
  });
}

String renderFeaturePr(
  Workspace ws,
  Templates templates,
  String topic,
  int? issue,
  String chains,
) => templates.render('feature-pr', {
  'title': titleOfTopic(topic),
  'topic': topic,
  'closes': issue == null ? 'no feature issue' : 'Closes #$issue',
  'requirements_url': '${Plan.dirOf(topic)}/requirements.md',
  'plan_url': '${Plan.dirOf(topic)}/plan.md',
  'branch': 'feat-$topic',
  'chains': chains,
});

String titleOfTopic(String topic) {
  final text = topic.split(RegExp(r'[_-]+')).join(' ');
  return text.isEmpty ? topic : text[0].toUpperCase() + text.substring(1);
}

/// Chain titles for templates that only have a [Chain].
String chainTitle(Chain c) => titleOfChain(c);
