import 'dart:convert';

import 'package:agentctl/src/agents/domain/entities/agent_entities.dart';
import 'package:agentctl/src/agents/domain/lessons_file.dart';
import 'package:agentctl/src/agents/domain/roles.dart';
import 'package:agentctl/src/agents/domain/rule_ids.dart';
import 'package:agentctl/src/chain/domain/entities/finding.dart';
import 'package:agentctl/src/chain/domain/entities/run_context.dart';
import 'package:agentctl/src/chain/domain/entities/run_state.dart';
import 'package:agentctl/src/chain/domain/ledger.dart';
import 'package:agentctl/src/chain/presentation/agents/agent_launcher.dart';
import 'package:agentctl/src/chain/presentation/report/github_reporter.dart';
import 'package:agentctl/src/chain/presentation/run/run_access.dart';
import 'package:agentctl/src/chain/presentation/run/run_records.dart';
import 'package:agentctl/src/chain/presentation/run/run_support.dart';
import 'package:agentctl/src/core/failure_bridge.dart';
import 'package:agentctl/src/github/domain/entities/github_entities.dart';
import 'package:agentctl/src/github/domain/repositories/git_hub_repository_interface.dart';
import 'package:agentctl/src/plan/domain/spec_text.dart';
import 'package:agentctl/src/workspace/domain/repo.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:injectable/injectable.dart';

final RegExp _entryPattern = RegExp(r'^- \*\*[\d-]+\*\* · \[(\w+)\] ');

const List<String> _reviewStages = <String>['spec', 'quality'];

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
    required this.github,
    required this.reporter,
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
  final GitHubRepositoryInterface github;
  final GitHubReporter reporter;

  String forRole(Role r) =>
      lessonsFor(ws, r, tags: lessonTags(r), max: budgets.lessonsMax);

  Future<String> appendLessons() async {
    final Map<String, Object?> disputes = records.disputes();
    final List<Finding> confirmed = _confirmedFindings();
    final List<String> hard = _climbedPhases(ledger.rows());
    final List<String> findings = <String>[
      for (final Finding f in confirmed)
        '${f.id} ${f.category}: ${f.title} — ${f.data['body']}',
    ];
    if (disputes.isEmpty && hard.isEmpty && findings.isEmpty) {
      return '';
    }
    final AgentOutcome o = await agents.runFixed(
      key: 'wrapup/lessons',
      role: role('lesson-scribe'),
      brief: sections(<(String, String)>[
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
    final StringBuffer added = StringBuffer();
    final Map<String, String> docs = <String, String>{};
    final List<(String, String)> candidates = <(String, String)>[];
    for (final Map<String, Object?> e in _entries(o)) {
      _addEntry(e, docs, added, candidates);
    }
    final Map<String, String> writes = await _cappedWrites(docs);
    writes.forEach(ws.write);
    for (final (String, String) c in candidates) {
      await _openCandidate(c.$1, c.$2);
    }
    for (final MapEntry<String, List<Finding>> p in _proposedRules(
      confirmed,
    ).entries) {
      await _openCandidate(
        _proposedCandidateTitle(p.key),
        <String>[
          'Proposed rule `${p.key}`, named by confirmed review findings.',
          '',
          for (final Finding f in p.value)
            '- ${f.id} ${f.category}: ${f.title} (${f.file}) — ${f.data['body']}',
          '',
          'Topic: $topic',
          'Chain: $tag',
          'PR: ${pr?.url ?? ''}',
        ].join('\n'),
      );
    }
    return added.toString().trim();
  }

  List<Finding> _confirmedFindings() => <Finding>[
    for (final String stage in _reviewStages)
      ...?records.reviewState(stage)?.confirmed,
  ];

  static List<String> _climbedPhases(List<LedgerRow> rows) {
    final Map<String, int> started = <String, int>{};
    for (final LaunchRow r in rows.whereType<LaunchRow>()) {
      final int? s = started[r.key];
      if (s == null || r.rung < s) {
        started[r.key] = r.rung;
      }
    }
    return <String>[
      for (final PassRow r in rows.whereType<PassRow>())
        if (started[r.key] case final int s? when r.rung > s)
          '${r.key} needed rung ${r.rung} (started at $s): ${r.lastFailure ?? ''}',
    ];
  }

  static Map<String, List<Finding>> _proposedRules(List<Finding> confirmed) {
    final Map<String, List<Finding>> proposed = <String, List<Finding>>{};
    for (final Finding f in confirmed) {
      if (isProposedRule(f.rule)) {
        proposed.putIfAbsent(f.rule, () => <Finding>[]).add(f);
      }
    }
    return proposed;
  }

  static List<Map<String, Object?>> _entries(AgentOutcome o) =>
      ((o.structured?['entries'] as List<Object?>?) ?? const <Object?>[])
          .cast<Map<String, Object?>>();

  void _drop(String reason, Map<String, Object?> e) {
    log('  lesson dropped: $reason — ${e['rule']}');
    ledger.record(LedgerRow.lessonDropped(reason: reason, entry: e));
  }

  String _renderLesson(Map<String, Object?> e) {
    final String lessonTag = '${e['tag']}';
    return repo.templates.render('lesson', <String, String>{
      'date': support.date(),
      'tag': lessonTagList.contains(lessonTag) ? lessonTag : 'general',
      'checkable': e['checkable'] == 'yes' ? 'yes' : 'no',
      'what': '${e['what_went_wrong']}',
      'rule': '${e['rule']}',
      'topic': topic,
      'chain': tag,
      'pr_url': pr?.url ?? '',
    }).trim();
  }

  static String? _rejection(String audience, String line) {
    final String? retired = <String>[...?retiredLessonPhrases[audience]]
        .where(line.contains)
        .firstOrNull;
    if (retired != null) {
      return 'agentctl derives what `$retired` asks the $audience for';
    }
    final String? covered = ruleCovering(line);
    return covered == null ? null : 'a lint rule enforces it: $covered';
  }

  void _addEntry(
    Map<String, Object?> e,
    Map<String, String> docs,
    StringBuffer added,
    List<(String, String)> candidates,
  ) {
    final String audience = '${e['audience']}';
    if (!lessonAudiences.contains(audience)) {
      _drop('unknown audience `$audience`', e);
      return;
    }
    final String line = _renderLesson(e);
    final String? reason = _rejection(audience, line);
    if (reason != null) {
      _drop(reason, e);
      return;
    }
    final String path = lessonsPath(audience);
    final String doc =
        docs[path] ??
        (ws.exists(path) ? ws.read(path) : '# Lessons: $audience\n');
    docs[path] = '${doc.trimRight()}\n$line\n';
    added.writeln('- $audience: ${e['rule']}');
    if (e['checkable'] == 'yes') {
      candidates.add((
        _lessonCandidateTitle('${e['rule']}'),
        '$line\n\nAudience: `$audience`\nTopic: $topic\n'
            'Chain: $tag\nPR: ${pr?.url ?? ''}',
      ));
    }
  }

  Future<Map<String, String>> _cappedWrites(Map<String, String> docs) async {
    final Map<String, String> writes = <String, String>{};
    for (final String audience in lessonAudiences) {
      final String path = lessonsPath(audience);
      final String? doc =
          docs[path] ?? (ws.exists(path) ? ws.read(path) : null);
      if (doc == null) {
        continue;
      }
      final String capped = await capLessons(doc);
      if (capped != doc || docs.containsKey(path)) {
        writes[path] = capped;
      }
    }
    return writes;
  }

  static String _lessonCandidateTitle(String rule) {
    final String sentence = rule.split(RegExp(r'(?<=[.!?])\s')).first.trim();
    final String clipped = sentence.length > 80
        ? sentence.substring(0, 80)
        : sentence;
    return 'Lint candidate: $clipped';
  }

  static String _proposedCandidateTitle(String rule) =>
      'Lint candidate: $rule (proposed rule)';

  Future<void> _openCandidate(String title, String body) async {
    try {
      final Issue? existing = await github.findIssue(title).orThrow();
      if (existing != null) {
        await github.commentIssue(existing.number, body).orThrow();
        return;
      }
      await reporter.ensureLabel('lint-candidate');
      await github
          .createIssue(
            title: title,
            body: body,
            labels: <String>['lint-candidate'],
          )
          .orThrow();
    } on Object catch (err) {
      log('  lint-candidate issue skipped: $err');
    }
  }

  Future<String> capLessons(
    String doc, {
    int cap = lessonsFileCap,
    int wordCap = lessonsWordCap,
  }) async {
    final List<String> entries = <String>[
      for (final String l in doc.split('\n'))
        if (l.startsWith('- ')) l,
    ];
    if (entries.length <= cap && _words(doc) <= wordCap) {
      return doc;
    }
    final AgentOutcome o = await agents.runFixed(
      key: 'wrapup/lessons-merge',
      role: role('scribe'),
      brief: sections(<(String, String)>[
        (
          '',
          'This lessons file has ${entries.length} entries and '
              '${_words(doc)} words; the caps are $cap entries and $wordCap '
              'words. Merge duplicates and near-duplicates, keep the most '
              'general wording and every distinct rule, and return the new '
              'list as markdown bullet lines in `text` (keep the '
              '`- **date** · [tag] [checkable: yes|no] … **Rule:** …` format '
              'with its `[checkable: …]` marker, newest date of a merged '
              'group; a merged group keeps one tag, the one most of its '
              'entries had).',
        ),
        ('Entries', entries.join('\n')),
      ]),
    );
    final List<String> merged = _mergedLines(o);
    final bool usable = merged.isNotEmpty && merged.length < entries.length;
    final List<String> kept = <String>[
      ..._newest(usable ? merged : entries, cap),
    ];
    return _fitWords(_head(doc), kept, wordCap);
  }

  static List<String> _mergedLines(AgentOutcome o) => <String>[
    for (final String l in '${o.structured?['text'] ?? ''}'.split('\n'))
      if (_knownEntry(l)) l,
  ];

  static String _head(String doc) => doc
      .split('\n')
      .takeWhile((String l) => !l.startsWith('- '))
      .join('\n')
      .trimRight();

  static String _fitWords(String head, List<String> kept, int wordCap) {
    String render() => '$head\n${kept.join('\n')}\n';
    while (kept.length > 1 && _words(render()) > wordCap) {
      kept.removeAt(0);
    }
    return render();
  }

  static int _words(String s) =>
      s.split(RegExp(r'\s+')).where((String w) => w.isNotEmpty).length;

  static List<String> _newest(List<String> l, int cap) =>
      l.length > cap ? l.sublist(l.length - cap) : l;

  static bool _knownEntry(String l) {
    final RegExpMatch? m = _entryPattern.firstMatch(l);
    return m != null && lessonTagList.contains(m.group(1));
  }
}
