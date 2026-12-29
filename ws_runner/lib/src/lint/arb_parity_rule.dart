import 'package:analyzer/dart/ast/ast.dart';
import 'package:ws_runner/src/lint/arb_source.dart';
import 'package:ws_runner/src/lint/lint_rule.dart';

/// `smriti/arb-parity`: Each `<x>_en.arb` and `<x>_bn.arb` pair has the same message keys and,
/// per key, the same placeholders.
///
/// ponytail: placeholders are read from the message text, so a placeholder
/// declared only in `@key` metadata is not compared, and a pair is matched by
/// file name only (`_en.arb` with `_bn.arb`).
class ArbParityRule extends LintRule {
  Map<String, String> _sources = const <String, String>{};

  @override
  String get id => 'smriti/arb-parity';

  @override
  String get guide => 'docs/guides/localization.md#Lint rules';

  @override
  List<String> get covers => const <String>[
    'smriti/arb-parity',
    'placeholders differ',
  ];

  @override
  bool get crossFile => true;

  @override
  bool appliesTo(String path) =>
      path.endsWith('_en.arb') || path.endsWith('_bn.arb');

  @override
  void prepare(Map<String, String> sources) {
    _sources = sources;
  }

  @override
  List<LintViolation> check(
    String path,
    String source, [
    CompilationUnit? unit,
  ]) {
    final String? siblingPath = arbSibling(path);
    if (siblingPath == null) {
      return const <LintViolation>[];
    }
    final ArbSource? self = ArbSource.parse(source);
    if (self == null) {
      return <LintViolation>[violation(path, 1, 'not a JSON object')];
    }
    final bool isEn = path.endsWith('_en.arb');
    final String? siblingSource = _sources[siblingPath];
    if (siblingSource == null) {
      return <LintViolation>[
        violation(path, 1, _missingFileMessage(isEn, siblingPath)),
      ];
    }
    final ArbSource? sibling = ArbSource.parse(siblingSource);
    if (sibling == null) {
      return const <LintViolation>[];
    }
    final Set<String> siblingKeys = sibling.keys.toSet();
    final List<LintViolation> found = <LintViolation>[];
    for (final String key in self.keys) {
      if (!siblingKeys.contains(key)) {
        found.add(
          violation(
            path,
            self.lineOf(key),
            _missingKeyMessage(isEn, key, siblingPath),
          ),
        );
      } else if (!isEn) {
        final LintViolation? drift = _placeholderDrift(
          path,
          self,
          sibling,
          key,
          siblingPath,
        );
        if (drift != null) {
          found.add(drift);
        }
      }
    }
    return found;
  }

  String _missingFileMessage(bool isEn, String siblingPath) => isEn
      ? 'the Bengali file $siblingPath does not exist'
      : 'the English file $siblingPath does not exist';

  String _missingKeyMessage(bool isEn, String key, String siblingPath) => isEn
      ? '"$key" is missing from $siblingPath'
      : '"$key" is not in $siblingPath';

  LintViolation? _placeholderDrift(
    String path,
    ArbSource self,
    ArbSource sibling,
    String key,
    String siblingPath,
  ) {
    final List<String> own = _names(self.message(key));
    final List<String> other = _names(sibling.message(key));
    if (own.join(',') == other.join(',')) {
      return null;
    }
    return violation(
      path,
      self.lineOf(key),
      '"$key" placeholders differ: $siblingPath has {${other.join(', ')}}, this file has {${own.join(', ')}}',
    );
  }

  List<String> _names(String? message) =>
      (message == null ? <String>{} : arbPlaceholders(message)).toList()
        ..sort();
}
