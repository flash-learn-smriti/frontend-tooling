library;

import 'package:agentctl/src/chain/domain/chain_titles.dart' show titleOfChain;
import 'package:agentctl/src/chain/domain/entities/finding.dart';
import 'package:agentctl/src/chain/domain/entities/review_state.dart';
import 'package:agentctl/src/chain/domain/ledger.dart';
import 'package:agentctl/src/plan/domain/spec.dart';
import 'package:agentctl/src/reporting/domain/run_stats.dart';
import 'package:agentctl/src/workspace/domain/host_profile.dart';
import 'package:agentctl/src/workspace/domain/templates.dart';
import 'package:agentctl/src/workspace/domain/trailers.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';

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
  required DateTime started,
  required DateTime now,
  String stack = '',
  String lessons = '',
  List<String> goldens = const <String>[],
  Map<String, Object?>? bench,
}) {
  final List<LedgerRow> records = ledger.rows();
  bool done(String phase, {String? step}) => commits.any(
    (TrailerCommit c) =>
        c.chain == chain.tag &&
        c.phase == phase &&
        (step == null || c.step == step),
  );
  String rungs(String step) {
    final List<String> parts = <String>[
      for (final String phase in <String>['red', 'green', 'snap', 'polish'])
        for (final TrailerCommit c in commits.where(
          (TrailerCommit c) => c.step == step && c.phase == phase,
        ))
          '$phase ${c.trailers['Rung'] == null ? '(no agent)' : 'r${c.trailers['Rung']}'}',
    ];
    return parts.isEmpty ? '' : ' · ${parts.join(' · ')}';
  }

  final String checklist = <String>[
    for (final Step s in chain.steps)
      '- [${done('done', step: s.id) ? 'x' : ' '}] ${s.id} ${s.title}${rungs(s.id)}',
    '- [${done('chain-gate') ? 'x' : ' '}] chain gate',
    for (final String stage in <String>['spec', 'quality'])
      '- [${commits.any((TrailerCommit c) => c.phase == 'review' && c.review == stage) ? 'x' : ' '}] $stage review',
  ].join('\n');

  final GateRow? chainGate = records
      .whereType<GateRow>()
      .where((GateRow r) => r.gate.startsWith('chain-gate '))
      .lastOrNull;
  final String gates = chainGate == null
      ? '_No workspace gate has run yet._'
      : '- chain: ${chainGate.ok ? '✅' : '❌'} ${chainGate.summary}';

  final String review = reviews.isEmpty
      ? '_Not reviewed yet._'
      : <String>[
          for (final MapEntry<String, ReviewState> e
              in reviews.entries) ...<String>[
            '**${_stageTitle(e.key)}:** ${e.value.confirmed.length} confirmed, ${e.value.findings.length - e.value.confirmed.length} refuted.',
            for (final Finding f in e.value.findings)
              '- ${f.refuted ? '~~' : ''}${f.id} ${f.category}: ${f.title}${f.refuted ? '~~ (refuted)' : ''}${f.deferred ? ' (deferred)' : ''}',
          ],
        ].join('\n');

  final List<Finding> deferred = <Finding>[
    for (final ReviewState e in reviews.values)
      for (final Finding f in e.deferred) f,
  ];
  final String deferredText = deferred.isEmpty
      ? '_None._'
      : <String>[
          'The agent could not fix these; they are open comments on this PR.',
          '',
          '| Finding | Title | File | Reason |',
          '| --- | --- | --- | --- |',
          for (final Finding f in deferred)
            '| ${f.id} | ${_cell(f.title)} | `${f.file}:${f.line}` | ${_cell(f.deferReason)} |',
        ].join('\n');

  final String rulings = disputes.isEmpty
      ? '_None._'
      : <String>[
          for (final MapEntry<String, Object?> e in disputes.entries)
            for (final Map<String, Object?> d
                in (e.value! as List<Object?>).cast<Map<String, Object?>>())
              '- ${e.key}: **${(d['ruling'] as Map<String, Object?>?)?['verdict']}** — ${(d['ruling'] as Map<String, Object?>?)?['reasoning']}',
        ].join('\n');

  final List<String> overrides = <String>[
    for (final OverrideRow r in records.whereType<OverrideRow>())
      '- `${r.key}`: ${r.reason}',
  ];
  final String overridesText = overrides.isEmpty
      ? '_None._'
      : <String>[
          '⚠️ A human replaced these gate verdicts. The work behind them was not judged by the gate: review it harder.',
          ...overrides,
        ].join('\n');

  final String lessonsText = lessons.isNotEmpty
      ? lessons
      : commits.any((TrailerCommit c) => c.phase == 'wrapup')
      ? '_See the wrap-up commit._'
      : '';

  final String goldensText = goldens.isEmpty
      ? '_No golden changed._'
      : <String>[
          'Review these in **Files changed** (swipe / onion skin). Merging accepts them.',
          for (final String g in goldens) '- $g',
        ].join('\n');

  return templates.render('chain-pr', <String, String>{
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

String _stageTitle(String stage) => switch (stage) {
  'spec' => 'Spec compliance',
  'clone' => 'Clone check',
  _ => 'Code quality',
};

String _cell(String text) => text.replaceAll('\n', ' ').replaceAll('|', r'\|');

String benchReport(Map<String, Object?>? bench) {
  if (bench == null) {
    return '_Benchmarks have not run yet._';
  }
  final List<Map<String, Object?>> rows =
      ((bench['rows'] as List<Object?>?) ?? const <dynamic>[])
          .cast<Map<String, Object?>>();
  final List<String> failed =
      ((bench['failed'] as List<Object?>?) ?? const <dynamic>[]).cast<String>();
  final List<String> missing =
      ((bench['missing'] as List<Object?>?) ?? const <dynamic>[])
          .cast<String>();
  final List<String> otherMachine =
      ((bench['other_machine'] as List<Object?>?) ?? const <dynamic>[])
          .cast<String>();
  String us(Object? v) => v == null ? '—' : (v as num).toStringAsFixed(1);
  String percent(Object? v, String none) => v == null ? none : '$v %';
  return <String>[
    if (rows.isEmpty) '_No benchmark in the workspace._',
    if (rows.isNotEmpty) ...<String>[
      '| Package | Benchmark | Baseline µs | Now µs | Δ time | Δ instructions | Δ peak memory |',
      '| --- | --- | ---: | ---: | ---: | ---: | ---: |',
      for (final Map<String, Object?> r in rows)
        '| ${r['package']} | ${r['name']}${(r['worse'] as List<Object?>? ?? const <Object?>[]).isEmpty ? '' : ' ⚠️'} | ${us(r['baseline_us'])} | ${us(r['us'])} | ${percent(r['delta_percent'], 'new')} | ${percent(r['instructions_delta_percent'], '—')} | ${percent(r['peak_rss_kb_delta_percent'], '—')} |',
      '',
      '_Medians on the machine that ran the chain. ⚠️ marks more than 25 % more time or peak memory, or 5 % more instructions, and more than the benchmark spread between baseline runs. Report-only; the baseline changes only through `${HostProfile.current.commands.benchBaseline ?? 'the benchmark baseline recipe'}`._',
    ],
    if (otherMachine.isNotEmpty)
      '⚠️ Baselines recorded on another machine or SDK, so compare with care: ${otherMachine.join(', ')}',
    if (missing.isNotEmpty)
      '⚠️ In the baseline but not run: ${missing.join('; ')}',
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
  final List<AgentRow> runs = ledger.agentRows.toList();
  if (runs.isEmpty) {
    return '_No agent has run yet._';
  }
  final Map<String, (int, double)> rows = <String, (int, double)>{};
  final Map<String, Usage> split = <String, Usage>{};
  final Map<String, (int, int, int)> shape = <String, (int, int, int)>{};
  final Map<String, (int, double)> byRole = <String, (int, double)>{};
  for (final AgentRow r in runs) {
    final int tokens = r.usage.total;
    final double cost = r.costUsd;
    final String key = '${r.key}|${r.role}|${r.rung}';
    final (int, double) prev = rows[key] ?? (0, 0.0);
    rows[key] = (prev.$1 + tokens, prev.$2 + cost);
    split[key] = (split[key] ?? const Usage()) + r.usage;
    final int calls = r.calls;
    final int peak = r.peakContext;
    final (int, int, int) s = shape[key] ?? (0, 0, 0);
    shape[key] = (s.$1 + 1, s.$2 + calls, peak > s.$3 ? peak : s.$3);
    final (int, double) role = byRole[r.role] ?? (0, 0.0);
    byRole[r.role] = (role.$1 + tokens, role.$2 + cost);
  }
  String money(double d) => '\$${d.toStringAsFixed(2)}';
  String k(int n) => n >= 1000000
      ? '${(n / 1000000).toStringAsFixed(2)}M'
      : '${(n / 1000).toStringAsFixed(1)}k';
  final String table = <String>[
    for (final MapEntry<String, (int, double)> e in rows.entries)
      () {
        final [String key, String role, String rung] = e.key.split('|');
        final int slash = key.indexOf('/');
        final String unit = slash < 0 ? key : key.substring(0, slash);
        final String phase = slash < 0 ? '' : key.substring(slash + 1);
        final (int n, int calls, int peak) = shape[e.key]!;
        final Usage u = split[e.key]!;
        return '| $unit | $phase | $role | ${rung == '0' ? '—' : rung} | '
            '$n | ${calls == 0 ? '—' : calls} | ${peak == 0 ? '—' : k(peak)} | '
            '${k(e.value.$1)} | ${k(u.input)} / ${k(u.output)} / '
            '${k(u.cacheRead + u.cacheWrite)} | ${money(e.value.$2)} |';
      }(),
  ].join('\n');
  final RunTimes times = runTimes(ledger.rows(), now: now);
  String dur(Duration d) => '${d.inHours}h ${d.inMinutes.remainder(60)}m';
  // ponytail: Ledgers from before run records have no run times, so the active
  // duration falls back to this run's clock alone.
  final Duration active = times.runs == 0
      ? now.difference(started)
      : times.active;
  return templates.render('cost-report', <String, String>{
    'rows': table,
    'by_role': <String>[
      for (final MapEntry<String, (int, double)> e in byRole.entries)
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
) => templates.render('feature-pr', <String, String>{
  'title': titleOfTopic(topic),
  'topic': topic,
  'closes': issue == null ? 'no feature issue' : 'Closes #$issue',
  'requirements_url': '${Plan.dirOf(topic)}/requirements.md',
  'plan_url': '${Plan.dirOf(topic)}/plan.md',
  'branch': '${HostProfile.current.branchPrefix}$topic',
  'chains': chains,
});

String titleOfTopic(String topic) {
  final String text = topic.split(RegExp('[_-]+')).join(' ');
  return text.isEmpty ? topic : text[0].toUpperCase() + text.substring(1);
}

String chainTitle(Chain c) => titleOfChain(c);
