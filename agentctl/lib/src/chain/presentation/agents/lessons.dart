import 'dart:convert';

import 'package:agentctl/src/agents/domain/lessons_file.dart';
import 'package:agentctl/src/agents/domain/roles.dart';
import 'package:agentctl/src/chain/domain/entities/finding.dart';
import 'package:agentctl/src/chain/domain/entities/run_context.dart';
import 'package:agentctl/src/chain/domain/entities/run_state.dart';
import 'package:agentctl/src/chain/domain/ledger.dart';
import 'package:agentctl/src/chain/presentation/agents/agent_launcher.dart';
import 'package:agentctl/src/chain/presentation/run/run_access.dart';
import 'package:agentctl/src/chain/presentation/run/run_records.dart';
import 'package:agentctl/src/chain/presentation/run/run_support.dart';
import 'package:agentctl/src/plan/domain/spec_text.dart';
import 'package:agentctl/src/workspace/domain/repo.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:injectable/injectable.dart';

final _entryPattern = RegExp(r'^- \*\*[\d-]+\*\* · \[(\w+)\] ');

/// The lessons a chain reads into its briefs and writes at wrap-up.
@LazySingleton(scope: 'run')
class Lessons with RunAccess {
  Lessons({
    required this.ctx,
    required this.store,
    required this.ws,
    required this.ledger,
    required this.repo,
    required this.agents,
    required this.records,
    required this.support,
  });

  @override
  final RunContext ctx;
  @override
  final RunStateStore store;
  final Workspace ws;
  final Ledger ledger;
  final Repo repo;
  final AgentLauncher agents;
  final RunRecords records;
  final RunSupport support;

  /// The lessons a brief for [r] carries: the newest that match its tags.
  String forRole(Role r) =>
      lessonsFor(ws, r, tags: lessonTags(r), max: budgets.lessonsMax);

  /// Lessons from this chain's disputes, hard phases and confirmed findings,
  /// appended per audience. Returns the entries added. The files are written
  /// after the last agent ran: an agent launched over a modified `docs/`
  /// would halt the run as a protected-path change.
  Future<String> appendLessons() async {
    final disputes = records.disputes();
    final rows = ledger.rows();
    // A phase is hard when it passed above the first rung it launched on.
    final started = <String, int>{};
    for (final r in rows.whereType<LaunchRow>()) {
      final s = started[r.key];
      if (s == null || r.rung < s) started[r.key] = r.rung;
    }
    final hard = [
      for (final r in rows.whereType<PassRow>())
        if (started[r.key] case final s? when r.rung > s)
          '${r.key} needed rung ${r.rung} (started at $s): '
              '${r.lastFailure ?? ''}',
    ];
    final findings = [
      for (final stage in ['spec', 'quality'])
        for (final f
            in records.reviewState(stage)?.confirmed ?? const <Finding>[])
          '${f.id} ${f.category}: ${f.title} — ${f.data['body']}',
    ];
    if (disputes.isEmpty && hard.isEmpty && findings.isEmpty) return '';
    final o = await agents.runFixed(
      key: 'wrapup/lessons',
      role: role('lesson-scribe'),
      brief: sections([
        (
          '',
          'Turn what went wrong in chain $tag of **$topic** into short, '
              'reusable lessons. One entry per distinct problem; skip anything '
              'specific to this feature that no future chain could reuse. '
              'Audience: `planner` (plan and step design), `test-writer`, '
              '`implementer` (also lint-fixer and fixer), `reviewer`. Tag '
              'each entry (see your prompt).',
        ),
        (
          'Test disputes and arbiter rulings',
          fenced(jsonEncode(disputes), 'json'),
        ),
        ('Phases that climbed the ladder', hard.join('\n')),
        ('Confirmed review findings', findings.join('\n')),
      ]),
    );
    final entries = ((o.structured?['entries'] as List?) ?? const [])
        .cast<Map<String, Object?>>();
    final added = StringBuffer();
    final docs = <String, String>{};
    for (final e in entries) {
      final audience = '${e['audience']}';
      if (!lessonAudiences.contains(audience)) {
        final reason = 'unknown audience `$audience`';
        log('  lesson dropped: $reason — ${e['rule']}');
        ledger.record(LedgerRow.lessonDropped(reason: reason, entry: e));
        continue;
      }
      final lessonTag = '${e['tag']}';
      final line = repo.templates.render('lesson', {
        'date': support.date(),
        'tag': lessonTagList.contains(lessonTag) ? lessonTag : 'general',
        'what': '${e['what_went_wrong']}',
        'rule': '${e['rule']}',
        'topic': topic,
        'chain': tag,
        'pr_url': pr?.url ?? '',
      }).trim();
      final path = lessonsPath(audience);
      final doc =
          docs[path] ??
          (ws.exists(path) ? ws.read(path) : '# Lessons: $audience\n');
      docs[path] = '${doc.trimRight()}\n$line\n';
      added.writeln('- $audience: ${e['rule']}');
    }
    // Every merge agent runs before the first write.
    final writes = <String, String>{};
    for (final audience in lessonAudiences) {
      final path = lessonsPath(audience);
      final doc = docs[path] ?? (ws.exists(path) ? ws.read(path) : null);
      if (doc == null) continue;
      final capped = await capLessons(doc);
      if (capped != doc || docs.containsKey(path)) writes[path] = capped;
    }
    writes.forEach(ws.write);
    return added.toString().trim();
  }

  /// [doc], a lessons file, kept within [cap] entries: duplicates are merged,
  /// then the newest entries stay. The cap is a hard limit.
  Future<String> capLessons(String doc, {int cap = lessonsFileCap}) async {
    final entries = [
      for (final l in doc.split('\n'))
        if (l.startsWith('- ')) l,
    ];
    if (entries.length <= cap) return doc;
    final o = await agents.runFixed(
      key: 'wrapup/lessons-merge',
      role: role('scribe'),
      brief: sections([
        (
          '',
          'This lessons file has ${entries.length} entries; the cap is '
              '$cap. Merge duplicates and near-duplicates, keep the most general '
              'wording and every distinct rule, and return the new list as '
              'markdown bullet lines in `text` (keep the `- **date** · [tag] … '
              '**Rule:** …` format, newest date of a merged group; a merged '
              'group keeps one tag, the one most of its entries had).',
        ),
        ('Entries', entries.join('\n')),
      ]),
    );
    final merged = [
      for (final l in '${o.structured?['text'] ?? ''}'.split('\n'))
        if (_knownEntry(l)) l,
    ];
    final usable = merged.isNotEmpty && merged.length < entries.length;
    final kept = _newest(usable ? merged : entries, cap);
    final head = doc
        .split('\n')
        .takeWhile((l) => !l.startsWith('- '))
        .join('\n');
    return '${head.trimRight()}\n${kept.join('\n')}\n';
  }

  static List<String> _newest(List<String> l, int cap) =>
      l.length > cap ? l.sublist(l.length - cap) : l;

  static bool _knownEntry(String l) {
    final m = _entryPattern.firstMatch(l);
    return m != null && lessonTagList.contains(m.group(1));
  }
}
