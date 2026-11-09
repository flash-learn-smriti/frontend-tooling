import 'entities/old_entry.dart';
import 'spec_text.dart';

final _struckBullet = RegExp(r'^\s*[-*]\s*~~\**(A\d+)\**');
final _separator = RegExp(r'^\s*[—\-:]?\s*');
final _blockId = RegExp(r'\s\^a\d+$');
final _listItem = RegExp(r'^\s*[-*]\s');

/// Every Decisions row of [plan], in order.
List<OldEntry> oldDecisions(String plan) {
  final lines = plan.split('\n');
  final entries = <OldEntry>[];
  var fenced = false;
  for (var i = 0; i < lines.length; i++) {
    final line = lines[i];
    if (line.trim().startsWith('```')) {
      fenced = !fenced;
      continue;
    }
    final match = decisionRowPattern.firstMatch(line);
    if (fenced || match == null) continue;
    final split = _topicEnd(line, match.end);
    final String topic;
    final String rest;
    if (split < 0) {
      topic = line.substring(match.end);
      rest = '';
    } else {
      topic = line.substring(match.end, split);
      final last = line.lastIndexOf('|');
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

/// Index of the first `|` from [from] outside `[[…]]`, backticks and `\|`.
int _topicEnd(String line, int from) {
  var i = from;
  while (i < line.length) {
    final c = line[i];
    if (c == r'\' && line.startsWith('|', i + 1)) {
      i += 2;
      continue;
    }
    if (c == '|') return i;
    final closer = c == '`'
        ? '`'
        : line.startsWith('[[', i)
        ? ']]'
        : null;
    if (closer != null) {
      final close = line.indexOf(closer, i + closer.length);
      if (close >= 0) {
        i = close + closer.length;
        continue;
      }
    }
    i++;
  }
  return -1;
}

/// Every acceptance bullet of [requirements], in order.
List<OldEntry> oldExamples(String requirements) {
  final lines = requirements.split('\n');
  final entries = <OldEntry>[];
  var fenced = false;
  var i = 0;
  while (i < lines.length) {
    final line = lines[i];
    if (line.trim().startsWith('```')) {
      fenced = !fenced;
      i++;
      continue;
    }
    final struck = _struckBullet.firstMatch(line);
    final match = struck ?? acceptanceBulletPattern.firstMatch(line);
    if (fenced || match == null) {
      i++;
      continue;
    }
    final first = line.substring(match.end).replaceFirst(_separator, '');
    final parts = [struck == null ? first : '~~$first'];
    var end = i + 1;
    while (end < lines.length) {
      final next = lines[end];
      if (next.trim().isEmpty ||
          next.startsWith('#') ||
          next.trim().startsWith('```') ||
          _listItem.hasMatch(next)) {
        break;
      }
      parts.add(next.trimLeft());
      end++;
    }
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
