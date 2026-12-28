import 'package:analyzer/dart/ast/ast.dart';
import 'package:ws_runner/src/quality/context.dart';

void checkDependencyCycles(QualityContext context) {
  final Map<String, String> owners = <String, String>{};
  for (final MapEntry<String, List<String>> entry
      in context.libraries.entries) {
    for (final String path in entry.value) {
      owners[path] = entry.key;
    }
  }

  final Map<String, Set<String>> graph = <String, Set<String>>{};
  final Map<String, int> offsets = <String, int>{};
  for (final MapEntry<String, List<String>> entry
      in context.libraries.entries) {
    final String owner = entry.key;
    graph[owner] = <String>{};
    for (final String path in entry.value) {
      for (final Directive directive in context.unit(path).directives) {
        if (directive is ImportDirective || directive is ExportDirective) {
          final Set<String> uris = <String>{};
          if (directive is ImportDirective) {
            uris
              ..add(directive.uri.stringValue ?? '')
              ..addAll(
                directive.configurations.map(
                  (Configuration config) => config.uri.stringValue ?? '',
                ),
              );
          } else if (directive is ExportDirective) {
            uris
              ..add(directive.uri.stringValue ?? '')
              ..addAll(
                directive.configurations.map(
                  (Configuration config) => config.uri.stringValue ?? '',
                ),
              );
          }
          for (final String uri in uris) {
            final String? resolved = context.resolve(path, uri);
            final String? target = resolved == null ? null : owners[resolved];
            if (target != null) {
              graph[owner]!.add(target);
              offsets.putIfAbsent(owner, () => directive.offset);
            }
          }
        }
      }
    }
  }

  int index = 0;
  final Map<String, int> indices = <String, int>{};
  final Map<String, int> low = <String, int>{};
  final List<String> stack = <String>[];
  final Set<String> onStack = <String>{};
  final Set<String> cyclic = <String>{};
  void visit(String node) {
    indices[node] = index;
    low[node] = index++;
    stack.add(node);
    onStack.add(node);
    for (final String next in graph[node]!) {
      if (!indices.containsKey(next)) {
        visit(next);
        if (low[next]! < low[node]!) {
          low[node] = low[next]!;
        }
      } else if (onStack.contains(next)) {
        if (indices[next]! < low[node]!) {
          low[node] = indices[next]!;
        }
      }
    }
    if (low[node] == indices[node]) {
      final List<String> component = <String>[];
      String member;
      do {
        member = stack.removeLast();
        onStack.remove(member);
        component.add(member);
      } while (member != node);
      if (component.length >= 2) {
        cyclic.addAll(component);
      }
    }
  }

  for (final String node in graph.keys) {
    if (!indices.containsKey(node)) {
      visit(node);
    }
  }
  for (final String owner in cyclic) {
    if (!context.targets.contains(owner)) {
      continue;
    }
    context.report(
      'dependency-cycles',
      owner,
      offsets[owner] ?? 0,
      'Library participates in an import/export cycle',
    );
  }
}
