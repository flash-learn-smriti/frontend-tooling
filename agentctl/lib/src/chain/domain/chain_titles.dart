import 'package:agentctl/src/plan/domain/spec.dart' show Chain;

String chainIssueTitle(String topic, String tag, String name) =>
    '[$topic] Chain $tag${name.isEmpty ? '' : ': $name'}';

String titleOfChain(Chain c) {
  final List<String> words = c.name.substring(3).split(RegExp('[-_]+'));
  final String text = words.join(' ');
  return text.isEmpty ? c.name : text[0].toUpperCase() + text.substring(1);
}

int? featureIssueNumber(String requirements) {
  final RegExpMatch? m = RegExp(
    r'^\|\s*\*\*GitHub issue\*\*\s*\|[^#\n]*#(\d+)',
    multiLine: true,
  ).firstMatch(requirements);
  return m == null ? null : int.parse(m[1]!);
}
