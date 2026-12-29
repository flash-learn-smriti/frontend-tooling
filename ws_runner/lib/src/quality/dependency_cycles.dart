import 'package:analyzer/dart/ast/ast.dart';
import 'package:ws_runner/src/quality/context.dart';

void checkDependencyCycles(QualityContext context) {
  final Map<String, Map<String, int>> graph = _buildGraph(context);
  final _StronglyConnected components = _StronglyConnected(graph)..visitAll();
  for (final Set<String> component in components.cycles) {
    _reportComponent(context, graph, component);
  }
}

Map<String, Map<String, int>> _buildGraph(QualityContext context) {
  final Map<String, String> owners = <String, String>{
    for (final MapEntry<String, List<String>> entry
        in context.libraries.entries)
      for (final String path in entry.value) path: entry.key,
  };
  final Map<String, Map<String, int>> graph = <String, Map<String, int>>{};
  for (final String owner in context.libraries.keys) {
    graph[owner] = _ownerEdges(context, owner, owners);
  }
  return graph;
}

Map<String, int> _ownerEdges(
  QualityContext context,
  String owner,
  Map<String, String> owners,
) {
  final Map<String, int> edges = <String, int>{};
  for (final NamespaceDirective directive
      in context.unit(owner).directives.whereType<NamespaceDirective>()) {
    for (final String path in context.resolveDirective(owner, directive)) {
      final String? target = owners[path];
      if (target != null && target != owner) {
        edges.putIfAbsent(target, () => directive.offset);
      }
    }
  }
  return edges;
}

void _reportComponent(
  QualityContext context,
  Map<String, Map<String, int>> graph,
  Set<String> component,
) {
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

class _StronglyConnected {
  _StronglyConnected(this._graph);

  final Map<String, Map<String, int>> _graph;
  final Map<String, int> _indices = <String, int>{};
  final Map<String, int> _low = <String, int>{};
  final List<String> _stack = <String>[];
  final Set<String> _onStack = <String>{};
  final List<Set<String>> cycles = <Set<String>>[];
  int _index = 0;

  void visitAll() {
    for (final String node in _graph.keys) {
      if (!_indices.containsKey(node)) {
        _visit(node);
      }
    }
  }

  void _visit(String node) {
    _open(node);
    for (final String next in _graph[node]!.keys) {
      if (!_indices.containsKey(next)) {
        _visit(next);
        _lowerLow(node, _low[next]!);
      } else if (_onStack.contains(next)) {
        _lowerLow(node, _indices[next]!);
      }
    }
    if (_low[node] == _indices[node]) {
      _closeComponent(node);
    }
  }

  void _open(String node) {
    _indices[node] = _index;
    _low[node] = _index++;
    _stack.add(node);
    _onStack.add(node);
  }

  void _lowerLow(String node, int candidate) {
    if (candidate < _low[node]!) {
      _low[node] = candidate;
    }
  }

  void _closeComponent(String node) {
    final Set<String> component = <String>{};
    String member;
    do {
      member = _stack.removeLast();
      _onStack.remove(member);
      component.add(member);
    } while (member != node);
    if (component.length >= 2) {
      cycles.add(component);
    }
  }
}
