import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/token.dart';
import 'package:analyzer/source/line_info.dart';

final RegExp _leadingSlashes = RegExp('^/+ ?');
final RegExp _whitespace = RegExp(r'\s');

/// One comment token of a parsed file.
class SourceComment {
  SourceComment(this.token, this.line, {required this.trailing});

  final Token token;
  final int line;

  /// Whether code precedes the comment on its line.
  final bool trailing;

  String get text => token.lexeme;
  int get offset => token.offset;
  bool get isBlock => text.startsWith('/*');
  bool get isDoc =>
      !isBlock && text.startsWith('///') && !text.startsWith('////');

  /// The text after the slashes and one space, without trailing space.
  String get body => text.replaceFirst(_leadingSlashes, '').trimRight();
}

/// Every comment in [unit], in source order.
List<SourceComment> sourceComments(CompilationUnit unit, String source) {
  final LineInfo info = unit.lineInfo;
  final List<SourceComment> out = <SourceComment>[];
  Token? t = unit.beginToken;
  while (t != null) {
    for (Token? c = t.precedingComments; c != null; c = c.next) {
      final int lineNumber = info.getLocation(c.offset).lineNumber;
      final int start = info.getOffsetOfLine(lineNumber - 1);
      out.add(
        SourceComment(
          c,
          lineNumber,
          trailing: source.substring(start, c.offset).trim().isNotEmpty,
        ),
      );
    }
    if (t.isEof) {
      break;
    }
    t = t.next;
  }
  return out;
}

final RegExp _ignore = RegExp(r'^ignore(_for_file)?\s*:(.*)$');

/// The diagnostic names an `// ignore:` or `// ignore_for_file:` [comment]
/// lists, or `null` when it is neither.
List<String>? ignoredNames(SourceComment comment) {
  if (comment.isBlock || comment.isDoc) {
    return null;
  }
  final RegExpMatch? m = _ignore.firstMatch(comment.body.trim());
  if (m == null) {
    return null;
  }
  return <String>[
    for (final String n in m.group(2)!.split(','))
      if (n.trim().isNotEmpty) n.trim().split(_whitespace).first,
  ];
}
