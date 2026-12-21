import 'package:agentctl/src/plan/domain/entities/step.dart';
import 'package:agentctl/src/plan/domain/postcondition_rules.dart';
import 'package:agentctl/src/plan/domain/spec_text.dart';

enum BreakingOrigin { stubs, doBullet, removes }

final class BreakingSymbol {
  const BreakingSymbol({required this.name, required this.origin});

  final String name;
  final BreakingOrigin origin;
}

final RegExp _doBullet = RegExp(
  r'^- (?:Delete|Remove|Drop|Rename)\b.*?`(\w+)`',
);

final RegExp _stubClass = RegExp(r'^\s*(?:\w+\s+)*?class\s+(\w+)');

final RegExp _stubFunction = RegExp(
  r'^\s*(?!(?:return|await|throw|new|else|if|for|while)\b)[\w<>?,]+\s+(\w+)\s*\([^)]*\)\s*(?:async\s*)?[;{]',
);

List<BreakingSymbol> breakingSymbols(Step step) {
  if (step.tdd == 'none') {
    return const <BreakingSymbol>[];
  }
  final List<BreakingSymbol> out = <BreakingSymbol>[];
  void add(String name, BreakingOrigin origin) {
    final BreakingSymbol symbol = BreakingSymbol(name: name, origin: origin);
    if (!out.any(
      (BreakingSymbol s) => s.name == symbol.name && s.origin == symbol.origin,
    )) {
      out.add(symbol);
    }
  }

  for (final String line in (markdownSection(step.body, 'Do') ?? '').split(
    '\n',
  )) {
    final RegExpMatch? m = _doBullet.firstMatch(line);
    if (m != null) {
      add(m[1]!, BreakingOrigin.doBullet);
    }
  }
  for (final String entry in step.deletes) {
    if (isSymbolEntry(entry)) {
      add(entry.split('.').last, BreakingOrigin.doBullet);
    }
  }
  for (final String line in step.stubs.split('\n')) {
    final RegExpMatch? cls = _stubClass.firstMatch(line);
    final RegExpMatch? fn = _stubFunction.firstMatch(line);
    if (cls != null) {
      add(cls[1]!, BreakingOrigin.stubs);
    } else if (fn != null) {
      add(fn[1]!, BreakingOrigin.stubs);
    }
  }
  for (final String name in step.removesTests) {
    add(name, BreakingOrigin.removes);
  }
  return out;
}
