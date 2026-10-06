import '../workspace.dart';

/// Renders `tool/agentctl/templates/<name>.md`. Every `{{key}}` is replaced;
/// a key with no value renders as `_none_` so a gap is visible, not silent.
class Templates {
  /// Reads through [read] when given: a run under self hosting passes the
  /// trusted root's, so no template an agent wrote reaches it.
  Templates(this.ws, {String Function(String rel)? read})
    : _read = read ?? ws.read;

  final Workspace ws;
  final String Function(String rel) _read;

  /// The text of template [name], unfilled.
  String source(String name) => _read('tool/agentctl/templates/$name.md');

  String render(String name, Map<String, String> values) =>
      fill(source(name), values);

  static String fill(String template, Map<String, String> values) {
    final out = template.replaceAllMapped(RegExp(r'\{\{(\w+)\}\}'), (m) {
      final v = values[m[1]];
      return v == null || v.trim().isEmpty ? '_none_' : v;
    });
    return '${out.replaceAll(RegExp(r'\n{3,}'), '\n\n').trim()}\n';
  }
}
