import 'package:agentctl/src/core/dart_source.dart' show stripComments;

List<String> uncommentedLines(String src) =>
    stripComments(_keepBlockNewlines(src)).split('\n');

String _keepBlockNewlines(String src) => src.replaceAllMapped(
  RegExp(r'/\*.*?\*/', dotAll: true),
  (Match m) => '\n' * '\n'.allMatches(m[0]!).length,
);
