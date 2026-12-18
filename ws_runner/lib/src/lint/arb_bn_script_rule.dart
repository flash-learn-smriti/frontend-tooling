import 'package:analyzer/dart/ast/ast.dart';
import 'package:ws_runner/src/lint/arb_source.dart';
import 'package:ws_runner/src/lint/lint_rule.dart';

/// ARB message keys whose `bn` text may stay Latin: brand and platform names,
/// example emails, input syntax and language endonyms.
const Set<String> arbBnScriptAllowlist = <String>{
  'deckOptionsStepsHint',
  'emailHint',
  'forgotPasswordEmailFieldHint',
  'sessionsBrowserChrome',
  'sessionsBrowserEdge',
  'sessionsBrowserFirefox',
  'sessionsBrowserOpera',
  'sessionsBrowserSafari',
  'sessionsPlatformAndroid',
  'sessionsPlatformIos',
  'sessionsPlatformLinux',
  'sessionsPlatformMacos',
  'sessionsPlatformWindows',
  'settingsLanguageEnglish',
};

/// `smriti/arb-bn-script`: every `bn` message whose text has letters contains Bengali script, unless
/// its key is on [arbBnScriptAllowlist].
///
/// ponytail: only message text outside ICU syntax is read, so a Latin word
/// that looks like a branch selector (a word directly before `{`) is not seen.
class ArbBnScriptRule extends LintRule {
  @override
  String get id => 'smriti/arb-bn-script';

  @override
  String get guide => 'docs/guides/localization.md#Lint rules';

  @override
  List<String> get covers => const <String>[
    'smriti/arb-bn-script',
    'has no Bengali script',
  ];

  @override
  bool appliesTo(String path) => path.endsWith('_bn.arb');

  @override
  List<LintViolation> check(
    String path,
    String source, [
    CompilationUnit? unit,
  ]) {
    final ArbSource? arb = ArbSource.parse(source);
    if (arb == null) {
      return const <LintViolation>[];
    }
    return <LintViolation>[
      for (final String key in arb.keys)
        if (!arbBnScriptAllowlist.contains(key) &&
            _lacksBengali(arb.message(key)))
          LintViolation(
            path: path,
            line: arb.lineOf(key),
            rule: id,
            guide: guide,
            message: '"$key" bn text has no Bengali script',
          ),
    ];
  }
}

final RegExp _simplePlaceholder = RegExp(r'\{\s*[A-Za-z_]\w*\s*\}');
final RegExp _icuHead = RegExp(
  r'\{\s*[A-Za-z_]\w*\s*,\s*(plural|select|selectordinal|number|date|time)\s*,?',
);
final RegExp _branchSelector = RegExp(r'(=\d+|[A-Za-z_]\w*)\s*(?=\{)');
final RegExp _letter = RegExp(r'\p{L}', unicode: true);
final RegExp _bengali = RegExp('[\u0980-\u09FF]');

bool _lacksBengali(String? message) {
  if (message == null) {
    return false;
  }
  final String visible = message
      .replaceAll(_simplePlaceholder, '')
      .replaceAll(_icuHead, '')
      .replaceAll(_branchSelector, '');
  return _letter.hasMatch(visible) && !_bengali.hasMatch(visible);
}
