import 'package:analyzer/dart/ast/ast.dart';
import 'package:ws_runner/src/lint/directive_reason.dart';
import 'package:ws_runner/src/lint/source_comments.dart';
import 'package:ws_runner/src/quality/quality_rules.dart';

final RegExp _start = RegExp('^$qualityIgnorePattern');
final RegExp _head = RegExp(r'^quality-ignore:\s*(\S*)\s*(.*)$');
final RegExp _whitespace = RegExp(r'\s+');
final RegExp _placeholder = RegExp(
  r'\b(?:TODO|FIXME|TBD)\b',
  caseSensitive: false,
);
const String _misplaced =
    'must stand before the first declaration: it covers the whole file';
const String _form = 'write `// quality-ignore: <rule-id> — <reason>`';

/// A valid `// quality-ignore: <rule-id> — <reason>` directive: its [rule]
/// is ignored for the whole file, and [line] is where it is written.
class QualityIgnore {
  const QualityIgnore(this.rule, this.line);

  final String rule;
  final int line;
}

/// A directive that is malformed or not acceptable, at [line].
class QualityIgnoreIssue {
  const QualityIgnoreIssue(this.line, this.message);

  final int line;
  final String message;
}

/// The directives of one file: the [valid] ones and the [issues] of the rest.
class QualityIgnores {
  const QualityIgnores(this.valid, this.issues);

  final List<QualityIgnore> valid;
  final List<QualityIgnoreIssue> issues;
}

class _Directive {
  const _Directive(this.rule, this.reason);

  final String rule;
  final String reason;
}

/// The quality-ignore directives of [unit], read from its own-line `//`
/// comments only, so text inside a string literal is never a directive. A
/// directive counts only before the first declaration, since it covers the
/// whole file.
QualityIgnores parseQualityIgnores(CompilationUnit unit, String source) {
  final List<QualityIgnore> valid = <QualityIgnore>[];
  final List<QualityIgnoreIssue> issues = <QualityIgnoreIssue>[];
  if (!source.contains(qualityIgnoreId)) {
    return QualityIgnores(valid, issues);
  }
  final int? declarationStart = _firstDeclarationStart(unit);
  for (final SourceComment comment in sourceComments(unit, source)) {
    if (comment.isBlock || comment.isDoc || !_start.hasMatch(comment.body)) {
      continue;
    }
    final _Directive? directive = _parse(comment.body);
    final String? problem = _problem(comment, directive, <String>{
      for (final QualityIgnore v in valid) v.rule,
    }, declarationStart);
    if (problem != null) {
      issues.add(QualityIgnoreIssue(comment.line, problem));
    } else {
      valid.add(QualityIgnore(directive!.rule, comment.line));
    }
  }
  return QualityIgnores(valid, issues);
}

String? _problem(
  SourceComment comment,
  _Directive? directive,
  Set<String> rulesIgnored,
  int? declarationStart,
) {
  if (comment.trailing) {
    return 'trailing `quality-ignore`; put the directive on its own line';
  }
  if (directive == null) {
    return 'malformed: $_form';
  }
  final String? content = _contentProblem(directive, rulesIgnored);
  if (content != null) {
    return content;
  }
  if (declarationStart != null && comment.offset >= declarationStart) {
    return _misplaced;
  }
  return null;
}

/// Where the first declaration starts, its doc comment and metadata included,
/// or `null` when the file declares nothing.
int? _firstDeclarationStart(CompilationUnit unit) {
  if (unit.declarations.isEmpty) {
    return null;
  }
  final CompilationUnitMember first = unit.declarations.first;
  final int doc = first.documentationComment?.offset ?? first.offset;
  return doc < first.offset ? doc : first.offset;
}

_Directive? _parse(String body) {
  final RegExpMatch? m = _head.firstMatch(body);
  if (m == null || m.group(1)!.isEmpty) {
    return null;
  }
  final String rule = m.group(1)!;
  final String rest = m.group(2)!.trim();
  if (rest.isEmpty) {
    return _Directive(rule, '');
  }
  if (!directiveSeparator.hasMatch(rest)) {
    return null;
  }
  return _Directive(rule, rest.replaceFirst(directiveSeparator, '').trim());
}

String? _contentProblem(_Directive directive, Set<String> rulesIgnored) {
  final String rule = directive.rule;
  final String reason = directive.reason;
  if (!qualityRuleIds.contains(rule)) {
    final List<String> known = qualityRuleIds.toList()..sort();
    return 'unknown rule `$rule`; known: ${known.join(', ')}';
  }
  if (reason.isEmpty) {
    return 'needs a reason: `// quality-ignore: $rule — <reason>`';
  }
  if (reason.split(_whitespace).length < 3) {
    return 'a reason of at least 3 words says why this file is right as it is';
  }
  if (_placeholder.hasMatch(reason)) {
    return 'a placeholder (TODO, FIXME, TBD) is not a reason';
  }
  if (workflowCitation.hasMatch(reason)) {
    return "a quality-ignore reason names the code's real limitation, not the plan or step that produced it";
  }
  if (rulesIgnored.contains(rule)) {
    return 'a second quality-ignore for `$rule` in this file; keep one';
  }
  return null;
}
