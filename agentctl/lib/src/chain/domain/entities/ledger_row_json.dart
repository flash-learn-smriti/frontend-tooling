part of 'ledger_row.dart';

// quality-ignore: cognitive-complexity — one arm per LedgerRow variant, each a literal map whose key order is the on-disk ledger format
// quality-ignore: cyclomatic-complexity — the switch is exhaustive over the sealed LedgerRow variants, one arm per kind, so its branch count is the variant count

extension LedgerRowJson on LedgerRow {
  Map<String, Object?> toJson() => switch (this) {
    RunStartRow() => <String, Object?>{'kind': 'run_start'},
    RunEndRow(:final int? exit) => <String, Object?>{
      'kind': 'run_end',
      'exit': ?exit,
    },
    InterruptedRow(:final String key) => <String, Object?>{
      'kind': 'interrupted',
      'key': key,
    },
    LaunchRow(
      :final String key,
      :final String role,
      :final int rung,
      :final int attempt,
      :final String model,
      :final String effort,
      :final String session,
      :final String launch,
    ) =>
      <String, Object?>{
        'kind': 'launch',
        'key': key,
        'role': role,
        'rung': rung,
        'attempt': attempt,
        'model': model,
        'effort': effort,
        'session': session,
        'launch': launch,
      },
    WatchdogRow(
      :final String key,
      :final String role,
      :final String limit,
      :final String session,
    ) =>
      <String, Object?>{
        'kind': 'watchdog',
        'key': key,
        'role': role,
        'limit': limit,
        'session': session,
      },
    GateWatchdogRow(
      :final String key,
      :final String gate,
      :final int seconds,
    ) =>
      <String, Object?>{
        'kind': 'watchdog',
        'key': key,
        'limit': 'gate',
        'gate': gate,
        'seconds': seconds,
      },
    SleepRow(:final String key, :final int seconds) => <String, Object?>{
      'kind': 'sleep',
      'key': key,
      'seconds': seconds,
    },
    OverrideRow(:final String key, :final String reason) => <String, Object?>{
      'kind': 'override',
      'key': key,
      'reason': reason,
    },
    PassRow(:final String key, :final int rung, :final String? lastFailure) =>
      <String, Object?>{
        'kind': 'pass',
        'key': key,
        'rung': rung,
        'last_failure': ?lastFailure,
      },
    NoProgressRow(
      :final String key,
      :final int rung,
      :final String fingerprint,
      :final String action,
    ) =>
      <String, Object?>{
        'kind': 'no_progress',
        'key': key,
        'rung': rung,
        'fingerprint': fingerprint,
        'action': action,
      },
    final AgentRow r when r.reconciled => <String, Object?>{
      'kind': 'agent',
      'key': r.key,
      'role': r.role,
      'rung': r.rung,
      'attempt': r.attempt,
      'model': r.model,
      'effort': r.effort,
      'session': r.session,
      'launch': r.launch,
      'subtype': r.subtype,
      'usage': r.usage.toJson(),
      'cost_usd': r.costUsd,
      'calls': r.calls,
    },
    final AgentRow r => <String, Object?>{
      'kind': 'agent',
      'launch': r.launch,
      'key': r.key,
      'role': r.role,
      'rung': r.rung,
      'attempt': r.attempt,
      'model': r.model,
      'effort': r.effort,
      'session': r.session,
      'subtype': r.subtype,
      'status': r.status,
      'turns': r.turns,
      'duration_ms': r.durationMs,
      'usage': r.usage.toJson(),
      'cost_usd': r.costUsd,
      'calls': r.calls,
      'context': <String, int>{'first': r.firstContext, 'peak': r.peakContext},
      if (r.tools.isNotEmpty) 'tools': r.tools,
      if (r.denials.isNotEmpty) 'denials': r.denials,
    },
    GateRow(
      :final String gate,
      :final String key,
      :final bool ok,
      :final int exit,
      :final String summary,
      :final int seconds,
      :final int? packagesRun,
      :final int? packagesCached,
    ) =>
      <String, Object?>{
        'kind': 'gate',
        'gate': gate,
        if (key.isNotEmpty) 'key': key,
        'ok': ok,
        'exit': exit,
        'summary': summary,
        'seconds': seconds,
        'packages_run': ?packagesRun,
        'packages_cached': ?packagesCached,
      },
    MutationRow(
      :final String key,
      :final int hunksTried,
      :final int survivors,
      :final int seconds,
      :final int skipped,
      :final List<String> notes,
    ) =>
      <String, Object?>{
        'kind': 'mutation',
        'key': key,
        'hunks_tried': hunksTried,
        'survivors': survivors,
        'seconds': seconds,
        if (skipped > 0) 'skipped': skipped,
        if (notes.isNotEmpty) 'notes': notes,
      },
    HaltRow(
      :final String where,
      :final String reason,
      :final String step,
      :final bool infra,
    ) =>
      <String, Object?>{
        'kind': 'halt',
        'where': where,
        'reason': reason,
        'step': step,
        if (infra) 'infra': true,
      },
    RulingRow(:final String step, :final String verdict) => <String, Object?>{
      'kind': 'ruling',
      'step': step,
      'verdict': verdict,
    },
    VerdictRow(
      :final String stage,
      :final String id,
      :final bool refuted,
      :final String source,
      :final String category,
      :final String title,
      :final String file,
      :final String rule,
    ) =>
      <String, Object?>{
        'kind': 'verdict',
        'stage': stage,
        'id': id,
        'refuted': refuted,
        'source': source,
        if (category.isNotEmpty) 'category': category,
        if (title.isNotEmpty) 'title': title,
        if (file.isNotEmpty) 'file': file,
        if (rule.isNotEmpty) 'rule': rule,
      },
    DeferredRow(
      :final String stage,
      :final String id,
      :final String reason,
      :final String rule,
      :final String file,
    ) =>
      <String, Object?>{
        'kind': 'deferred',
        'stage': stage,
        'id': id,
        'reason': reason,
        if (rule.isNotEmpty) 'rule': rule,
        if (file.isNotEmpty) 'file': file,
      },
    LessonDroppedRow(:final String reason, :final Map<String, Object?> entry) =>
      <String, Object?>{
        'kind': 'lesson_dropped',
        'reason': reason,
        'entry': entry,
      },
    RetryRow(:final String what, :final int attempts, :final int seconds) =>
      <String, Object?>{
        'kind': 'retry',
        'what': what,
        'attempts': attempts,
        'seconds': seconds,
      },
    RevertedRow(:final List<String> paths) => <String, Object?>{
      'kind': 'reverted',
      'paths': paths,
    },
    RedactedRow(:final String where, :final List<String> names) =>
      <String, Object?>{'kind': 'redacted', 'where': where, 'names': names},
    AmendmentRow(
      :final String step,
      :final String sha,
      :final String summary,
    ) =>
      <String, Object?>{
        'kind': 'amendment',
        'step': step,
        'sha': sha,
        'summary': summary,
      },
    WarningRow(:final String where, :final String message) => <String, Object?>{
      'kind': 'warning',
      'where': where,
      'message': message,
    },
    UnknownRow(:final Map<String, Object?> raw) => raw,
  };
}
