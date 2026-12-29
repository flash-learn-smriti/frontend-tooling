library;

import 'package:agentctl/src/chain/domain/entities/finding.dart';
import 'package:agentctl/src/chain/domain/entities/review_state.dart';
import 'package:agentctl/src/chain/domain/ledger.dart';
import 'package:agentctl/src/plan/domain/spec.dart';
import 'package:agentctl/src/reporting/domain/run_stats.dart';
import 'package:agentctl/src/workspace/domain/host_profile.dart';
import 'package:agentctl/src/workspace/domain/templates.dart';
import 'package:agentctl/src/workspace/domain/trailers.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';

class ChainPrFacts {
  const ChainPrFacts({
    required this.topic,
    required this.chain,
    required this.status,
    required this.commits,
    required this.ledger,
    required this.disputes,
    required this.reviews,
    required this.chainIssue,
    required this.featureIssue,
    required this.featureBranch,
    required this.narrative,
    required this.started,
    required this.now,
    this.stack = '',
    this.lessons = '',
    this.goldens = const <String>[],
    this.bench,
  });

  final String topic;
  final Chain chain;
  final String status;
  final List<TrailerCommit> commits;
  final Ledger ledger;
  final Map<String, Object?> disputes;
  final Map<String, ReviewState> reviews;
  final int? chainIssue;
  final int? featureIssue;
  final String featureBranch;
  final String narrative;
  final DateTime started;
  final DateTime now;
  final String stack;
  final String lessons;
  final List<String> goldens;
  final Map<String, Object?>? bench;
}

String renderChainPr(Templates templates, ChainPrFacts facts) {
  final List<LedgerRow> records = facts.ledger.rows();
  return templates.render('chain-pr', <String, String>{
    'chain': facts.chain.tag,
    'topic': facts.topic,
    'closes': facts.chainIssue == null
        ? 'tracked in its sub-issue'
        : 'Closes #${facts.chainIssue}',
    'stack': facts.stack.isEmpty
        ? 'Targets `${facts.featureBranch}`'
        : facts.stack,
    'issue': facts.featureIssue == null
        ? 'the feature issue'
        : '#${facts.featureIssue}',
    'status': facts.status,
    'narrative': facts.narrative,
    'checklist': _checklistText(facts.chain, facts.commits),
    'gates': _gatesText(records),
    'review': _reviewText(facts.reviews),
    'deferred': _deferredText(facts.reviews),
    'rulings': _rulingsText(facts.disputes),
    'overrides': _overridesText(records),
    'goldens': _goldensText(facts.goldens),
    'bench': benchReport(facts.bench),
    'cost': costReport(templates, facts.ledger, facts.started, facts.now),
    'lessons': _lessonsText(facts.lessons, facts.commits),
    'feature_branch': facts.featureBranch,
  });
}

const List<String> _rungPhases = <String>['red', 'green', 'snap', 'polish'];

bool _phaseDone(
  Chain chain,
  List<TrailerCommit> commits,
  String phase, {
  String? step,
}) => commits.any(
  (TrailerCommit c) =>
      c.chain == chain.tag &&
      c.phase == phase &&
      (step == null || c.step == step),
);

String _checkbox(bool done) => done ? 'x' : ' ';

String _rungsText(List<TrailerCommit> commits, String step) {
  final List<String> parts = <String>[
    for (final String phase in _rungPhases)
      for (final TrailerCommit c in commits.where(
        (TrailerCommit c) => c.step == step && c.phase == phase,
      ))
        '$phase ${_rungLabel(c)}',
  ];
  return parts.isEmpty ? '' : ' · ${parts.join(' · ')}';
}

String _rungLabel(TrailerCommit c) {
  final String? rung = c.trailers['Rung'];
  return rung == null ? '(no agent)' : 'r$rung';
}

String _checklistText(Chain chain, List<TrailerCommit> commits) => <String>[
  for (final Step s in chain.steps)
    '- [${_checkbox(_phaseDone(chain, commits, 'done', step: s.id))}] ${s.id} ${s.title}${_rungsText(commits, s.id)}',
  '- [${_checkbox(_phaseDone(chain, commits, 'chain-gate'))}] chain gate',
  for (final String stage in <String>['spec', 'quality'])
    '- [${_checkbox(commits.any((TrailerCommit c) => c.phase == 'review' && c.review == stage))}] $stage review',
].join('\n');

String _gatesText(List<LedgerRow> records) {
  final GateRow? chainGate = records
      .whereType<GateRow>()
      .where((GateRow r) => r.gate.startsWith('chain-gate '))
      .lastOrNull;
  if (chainGate == null) {
    return '_No workspace gate has run yet._';
  }
  return '- chain: ${chainGate.ok ? '✅' : '❌'} ${chainGate.summary}';
}

String _reviewText(Map<String, ReviewState> reviews) {
  if (reviews.isEmpty) {
    return '_Not reviewed yet._';
  }
  return <String>[
    for (final MapEntry<String, ReviewState> e in reviews.entries) ...<String>[
      '**${_stageTitle(e.key)}:** ${e.value.confirmed.length} confirmed, ${e.value.findings.length - e.value.confirmed.length} refuted.',
      for (final Finding f in e.value.findings) _findingLine(f),
    ],
  ].join('\n');
}

String _findingLine(Finding f) =>
    '- ${f.refuted ? '~~' : ''}${f.id} ${f.category}: ${f.title}${f.refuted ? '~~ (refuted)' : ''}${f.deferred ? ' (deferred)' : ''}';

String _deferredText(Map<String, ReviewState> reviews) {
  final List<Finding> deferred = <Finding>[
    for (final ReviewState e in reviews.values)
      for (final Finding f in e.deferred) f,
  ];
  if (deferred.isEmpty) {
    return '_None._';
  }
  return <String>[
    'The agent could not fix these; they are open comments on this PR.',
    '',
    '| Finding | Title | File | Reason |',
    '| --- | --- | --- | --- |',
    for (final Finding f in deferred)
      '| ${f.id} | ${_cell(f.title)} | `${f.file}:${f.line}` | ${_cell(f.deferReason)} |',
  ].join('\n');
}

String _rulingsText(Map<String, Object?> disputes) {
  if (disputes.isEmpty) {
    return '_None._';
  }
  return <String>[
    for (final MapEntry<String, Object?> e in disputes.entries)
      for (final Map<String, Object?> d
          in (e.value! as List<Object?>).cast<Map<String, Object?>>())
        _rulingLine(e.key, d),
  ].join('\n');
}

String _rulingLine(String id, Map<String, Object?> dispute) {
  final Map<String, Object?>? ruling =
      dispute['ruling'] as Map<String, Object?>?;
  return '- $id: **${ruling?['verdict']}** — ${ruling?['reasoning']}';
}

String _overridesText(List<LedgerRow> records) {
  final List<String> overrides = <String>[
    for (final OverrideRow r in records.whereType<OverrideRow>())
      '- `${r.key}`: ${r.reason}',
  ];
  if (overrides.isEmpty) {
    return '_None._';
  }
  return <String>[
    '⚠️ A human replaced these gate verdicts. The work behind them was not judged by the gate: review it harder.',
    ...overrides,
  ].join('\n');
}

String _lessonsText(String lessons, List<TrailerCommit> commits) {
  if (lessons.isNotEmpty) {
    return lessons;
  }
  final bool wrapUp = commits.any((TrailerCommit c) => c.phase == 'wrapup');
  return wrapUp ? '_See the wrap-up commit._' : '';
}

String _goldensText(List<String> goldens) {
  if (goldens.isEmpty) {
    return '_No golden changed._';
  }
  return <String>[
    'Review these in **Files changed** (swipe / onion skin). Merging accepts them.',
    for (final String g in goldens) '- $g',
  ].join('\n');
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
