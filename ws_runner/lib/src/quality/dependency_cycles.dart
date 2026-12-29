import 'package:analyzer/dart/ast/ast.dart';
import 'package:ws_runner/src/quality/context.dart';

void checkDependencyCycles(QualityContext context) {
  final Map<String, String> owners = <String, String>{
    for (final MapEntry<String, List<String>> entry
        in context.libraries.entries)
      for (final String path in entry.value) path: entry.key,
  };
  final Map<String, Map<String, int>> graph = <String, Map<String, int>>{};
  for (final String owner in context.libraries.keys) {
    final Map<String, int> edges = graph[owner] = <String, int>{};
    for (final NamespaceDirective directive
        in context.unit(owner).directives.whereType<NamespaceDirective>()) {
      for (final String path in context.resolveDirective(owner, directive)) {
        final String? target = owners[path];
        if (target != null && target != owner) {
          edges.putIfAbsent(target, () => directive.offset);
        }
      }
    }
  }

  int index = 0;
  final Map<String, int> indices = <String, int>{};
  final Map<String, int> low = <String, int>{};
  final List<String> stack = <String>[];
  final Set<String> onStack = <String>{};
  void visit(String node) {
    indices[node] = index;
    low[node] = index++;
    stack.add(node);
    onStack.add(node);
    for (final String next in graph[node]!.keys) {
      if (!indices.containsKey(next)) {
        visit(next);
        if (low[next]! < low[node]!) {
          low[node] = low[next]!;
        }
      } else if (onStack.contains(next) && indices[next]! < low[node]!) {
        low[node] = indices[next]!;
      }
    }
    if (low[node] != indices[node]) {
      return;
    }
    final Set<String> component = <String>{};
    String member;
    do {
      member = stack.removeLast();
      onStack.remove(member);
      component.add(member);
    } while (member != node);
    if (component.length < 2) {
      return;
    }
    for (final String owner in component) {
      final Map<String, int> edges = graph[owner]!;
      final String target = edges.keys.firstWhere(component.contains);
      context.report(
        'dependency-cycles',
        owner,
        edges[target]!,
        'Library participates in an import/export cycle',
      );
    }
  }

  for (final String node in graph.keys) {
    if (!indices.containsKey(node)) {
      visit(node);
    }
  }
}
