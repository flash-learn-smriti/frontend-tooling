import 'package:agentctl/src/workspace/domain/host_profile.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';

class Templates {
  Templates(this.ws, {String Function(String rel)? read})
    : _read = read ?? ws.read;

  final Workspace ws;
  final String Function(String rel) _read;

  String source(String name) =>
      _read(HostProfile.current.agentctlPath('templates/$name.md'));

  String render(String name, Map<String, String> values) =>
      fill(source(name), values);

  static String fill(String template, Map<String, String> values) {
    final String out = template.replaceAllMapped(RegExp(r'\{\{(\w+)\}\}'), (
      Match m,
    ) {
      final String? v = values[m[1]];
      return v == null || v.trim().isEmpty ? '_none_' : v;
    });
    return '${out.replaceAll(RegExp(r'\n{3,}'), '\n\n').trim()}\n';
  }
}
