import 'package:agentctl/src/plan/domain/spec.dart' show Chain;

/// `[topic] Chain NN: name` — the prefix alone finds it.
String chainIssueTitle(String topic, String tag, String name) =>
    '[$topic] Chain $tag${name.isEmpty ? '' : ': $name'}';

String titleOfChain(Chain c) {
  final words = c.name.substring(3).split(RegExp(r'[-_]+'));
  final text = words.join(' ');
  return text.isEmpty ? c.name : text[0].toUpperCase() + text.substring(1);
}

/// The feature issue number from requirements.md's `**GitHub issue**` cell.
int? featureIssueNumber(String requirements) {
  final m = RegExp(
    r'^\|\s*\*\*GitHub issue\*\*\s*\|[^#\n]*#(\d+)',
    multiLine: true,
  ).firstMatch(requirements);
  return m == null ? null : int.parse(m[1]!);
}
