import '../workspace.dart';

/// Renders `tool/agentctl/templates/<name>.md`. Every `{{key}}` is replaced;
/// a key with no value renders as `_none_` so a gap is visible, not silent.
class Templates {
  Templates(this.ws);

  final Workspace ws;

  String render(String name, Map<String, String> values) {
    final template = ws.read('tool/agentctl/templates/$name.md');
    return fill(template, values);
  }

  static String fill(String template, Map<String, String> values) {
    final out = template.replaceAllMapped(RegExp(r'\{\{(\w+)\}\}'), (m) {
      final v = values[m[1]];
      return v == null || v.trim().isEmpty ? '_none_' : v;
    });
    return '${out.replaceAll(RegExp(r'\n{3,}'), '\n\n').trim()}\n';
  }
}
