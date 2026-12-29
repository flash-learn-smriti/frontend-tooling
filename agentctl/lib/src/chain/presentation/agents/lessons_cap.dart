import 'package:agentctl/src/agents/domain/entities/agent_entities.dart';
import 'package:agentctl/src/agents/domain/roles.dart';
import 'package:agentctl/src/chain/presentation/agents/agent_launcher.dart';
import 'package:agentctl/src/plan/domain/spec_text.dart';

final RegExp _entryPattern = RegExp(r'^- \*\*[\d-]+\*\* · \[(\w+)\] ');

class LessonsCap {
  const LessonsCap(this.agents);

  final AgentLauncher agents;

  Future<String> cap(
    String doc, {
    required int cap,
    required int wordCap,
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
