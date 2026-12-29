import 'package:agentctl/src/plan/domain/entities/old_entry.dart';
import 'package:agentctl/src/plan/domain/spec_text.dart';

final RegExp _struckBullet = RegExp(r'^\s*[-*]\s*~~\**(A\d+)\**');
final RegExp _separator = RegExp(r'^\s*[—\-:]?\s*');
final RegExp _blockId = RegExp(r'\s\^a\d+$');
final RegExp _listItem = RegExp(r'^\s*[-*]\s');

List<OldEntry> oldDecisions(String plan) {
  final List<String> lines = plan.split('\n');
  final List<OldEntry> entries = <OldEntry>[];
  bool fenced = false;
  for (int i = 0; i < lines.length; i++) {
    final String line = lines[i];
    if (line.trim().startsWith('```')) {
      fenced = !fenced;
      continue;
    }
    final RegExpMatch? match = decisionRowPattern.firstMatch(line);
    if (fenced || match == null) {
      continue;
    }
    final int split = _topicEnd(line, match.end);
    final String topic;
    final String rest;
    if (split < 0) {
      topic = line.substring(match.end);
      rest = '';
    } else {
      topic = line.substring(match.end, split);
      final int last = line.lastIndexOf('|');
      rest = line.substring(split + 1, last > split ? last : line.length);
    }
    entries.add(
      OldEntry(
        id: match[1]!,
        topic: topic.trim(),
        text: rest.trim().replaceAll(r'\|', '|'),
        start: i,
        end: i + 1,
      ),
    );
  }
  return entries;
}

int _topicEnd(String line, int from) {
  int i = from;
  while (i < line.length) {
    final String c = line[i];
    if (c == r'\' && line.startsWith('|', i + 1)) {
      i += 2;
      continue;
    }
    if (c == '|') {
      return i;
    }
    i = _closedSpanEnd(line, i) ?? i + 1;
  }
  return -1;
}

int? _closedSpanEnd(String line, int i) {
  final String? closer = _closerAt(line, i);
  if (closer == null) {
    return null;
  }
  final int close = line.indexOf(closer, i + closer.length);
  return close < 0 ? null : close + closer.length;
}

String? _closerAt(String line, int i) {
  if (line[i] == '`') {
    return '`';
  }
  return line.startsWith('[[', i) ? ']]' : null;
}

List<OldEntry> oldExamples(String requirements) {
  final List<String> lines = requirements.split('\n');
  final List<OldEntry> entries = <OldEntry>[];
  bool fenced = false;
  int i = 0;
  while (i < lines.length) {
    final String line = lines[i];
    if (line.trim().startsWith('```')) {
      fenced = !fenced;
      i++;
      continue;
    }
    final RegExpMatch? struck = _struckBullet.firstMatch(line);
    final RegExpMatch? match =
        struck ?? acceptanceBulletPattern.firstMatch(line);
    if (fenced || match == null) {
      i++;
      continue;
    }
    final String first = line.substring(match.end).replaceFirst(_separator, '');
    final List<String> continuation = _continuationLines(lines, i + 1);
    final int end = i + 1 + continuation.length;
    final List<String> parts = <String>[
      if (struck == null) first else '~~$first',
      ...continuation,
    ];
    entries.add(
      OldEntry(
        id: match[1]!,
        text: parts.join('\n').trimRight().replaceFirst(_blockId, ''),
        start: i,
        end: end,
      ),
    );
    i = end;
  }
  return entries;
}

List<String> _continuationLines(List<String> lines, int from) {
  final List<String> out = <String>[];
  for (int end = from; end < lines.length; end++) {
    if (_endsExample(lines[end])) {
      break;
    }
    out.add(lines[end].trimLeft());
  }
  return out;
}

bool _endsExample(String next) =>
    next.trim().isEmpty ||
    next.startsWith('#') ||
    next.trim().startsWith('```') ||
    _listItem.hasMatch(next);
