import 'package:analyzer/dart/ast/ast.dart';
import 'package:path/path.dart' as p;
import 'package:ws_runner/src/host/host_layout.dart';
import 'package:ws_runner/src/lint/lint_rule.dart';

// quality-ignore: cohesion — appliesTo and reportsOn test README and lib path patterns only, and prepare and check own the source index

const String _marker = 'ponytail:';
final RegExp _markerPattern = RegExp(_marker);
RegExp get _readme => HostLayout.packagePattern(r'README\.md$');
RegExp get _libSource => HostLayout.packagePattern(r'lib/.+\.dart$');
final RegExp _knownHeading = RegExp(r'^(#{1,6})\s+Known\s+(?:gaps|limits)\b');
final RegExp _heading = RegExp(r'^(#{1,6})\s');
final RegExp _bullet = RegExp(r'^\s*[-*]\s+');
final RegExp _backticked = RegExp('`([^`]+)`');
final RegExp _word = RegExp('[A-Za-z0-9]+');

/// `smriti/ponytail-known-gaps`: every `ponytail:` in a package's `lib/` is
/// listed under its README's known gaps section, and every listed gap has one.
class PonytailKnownGapsRule extends LintRule {
  PonytailKnownGapsRule()
    : super(
        id: 'smriti/ponytail-known-gaps',
        guide: 'docs/guides/code_style.md#Comments',
        covers: const <String>['smriti/ponytail-known-gaps'],
        crossFile: true,
      );

  Map<String, String> _sources = const <String, String>{};
  Map<String, List<_Site>> _sites = <String, List<_Site>>{};

  @override
  bool appliesTo(String path) =>
      _readme.hasMatch(path) || _libSource.hasMatch(path);

  @override
  bool reportsOn(String path) => _readme.hasMatch(path);

  @override
  void prepare(Map<String, String> sources) {
    _sources = sources;
    _sites = <String, List<_Site>>{};
  }

  List<_Site> _sitesOf(String pkg) => _sites.putIfAbsent(pkg, () {
    final List<_Site> out = <_Site>[];
    final String prefix = '$pkg/lib/';
    for (final MapEntry<String, String> e in _sources.entries) {
      if (e.key.startsWith(prefix) &&
          _libSource.hasMatch(e.key) &&
          _markerPattern.hasMatch(e.value)) {
        out.addAll(_sitesIn(e.key.substring(pkg.length + 1), e.value));
      }
    }
    return out;
  });

  @override
  List<LintViolation> check(
    String path,
    String source, [
    CompilationUnit? unit,
  ]) {
    final RegExpMatch? m = _readme.firstMatch(path);
    if (m == null) {
      return const <LintViolation>[];
    }
    final _Known known = _Known.parse(source.split('\n'));
    final int? heading = known.heading;
    if (heading == null) {
      return const <LintViolation>[];
    }
    final List<_Site> sites = _sitesOf(m.group(1)!);
    return <LintViolation>[
      for (final _Site site in sites)
        if (!known.gaps.any((_Gap gap) => gap.names(site)))
          violation(
            path,
            heading,
            'ponytail: ${site.file} "${site.phrase}" is not listed under Known gaps',
          ),
      for (final _Gap gap in known.gaps)
        if (!sites.any(gap.names))
          violation(
            path,
            gap.line,
            "Known gaps entry matches no ponytail: in this package's lib/",
          ),
    ];
  }
}

List<_Site> _sitesIn(String file, String source) {
  final List<String> lines = source.split('\n');
  return <_Site>[
    for (int i = 0; i < lines.length; i++)
      if (_isSiteLine(lines[i])) _Site(file, _phraseAt(lines, i)),
  ];
}

bool _isSiteLine(String line) {
  final String trimmed = line.trim();
  return trimmed.startsWith('//') && trimmed.contains(_marker);
}

List<String> _phraseAt(List<String> lines, int at) {
  final String first = lines[at].trim();
  final String style = first.startsWith('///') ? '///' : '//';
  final StringBuffer out = StringBuffer(
    first.substring(first.indexOf(_marker) + _marker.length),
  );
  for (int j = at + 1; j < lines.length; j++) {
    final String next = lines[j].trim();
    if (!next.startsWith(style) ||
        next.contains(_marker) ||
        (style == '//' && next.startsWith('///'))) {
      break;
    }
    out
      ..write(' ')
      ..write(next.substring(style.length));
  }
  return _words(out.toString());
}

List<String> _words(String text) => <String>[
  for (final RegExpMatch m in _word.allMatches(text)) m.group(0)!,
];

class _Site {
  _Site(this.file, List<String> words)
    : base = p.posix.basename(file),
      phrase = words.take(4).join(' '),
      key = ' ${words.take(4).map((String w) => w.toLowerCase()).join(' ')} ';

  final String file;
  final String base;
  final String phrase;
  final String key;
}

class _Gap {
  _Gap(this.line, this.text);

  final int line;
  String text;

  bool names(_Site site) {
    final bool named = _backticked
        .allMatches(text)
        .any((RegExpMatch m) => p.posix.basename(m.group(1)!) == site.base);
    final String norm =
        ' ${_words(text).map((String w) => w.toLowerCase()).join(' ')} ';
    return named && norm.contains(site.key);
  }
}

class _Known {
  _Known();

  factory _Known.parse(List<String> lines) {
    final _Known out = _Known();
    final _KnownParser parser = _KnownParser(out);
    for (int i = 0; i < lines.length; i++) {
      parser.feed(i, lines[i]);
    }
    return out;
  }

  int? heading;
  final List<_Gap> gaps = <_Gap>[];
}

class _KnownParser {
  _KnownParser(this._out);

  final _Known _out;
  int? _level;
  _Gap? _open;

  void feed(int index, String line) {
    final RegExpMatch? h = _heading.firstMatch(line);
    if (h != null) {
      _onHeading(index, line, h);
    } else if (_level != null) {
      _onBody(index, line);
    }
  }

  void _onHeading(int index, String line, RegExpMatch h) {
    _open = null;
    final int? level = _level;
    if (level != null && h.group(1)!.length <= level) {
      _level = null;
    }
    final RegExpMatch? known = _knownHeading.firstMatch(line);
    if (known != null && _level == null) {
      _level = known.group(1)!.length;
      _out.heading ??= index + 1;
    }
  }

  void _onBody(int index, String line) {
    final _Gap? open = _open;
    if (line.trim().isEmpty) {
      _open = null;
    } else if (_bullet.hasMatch(line)) {
      final _Gap gap = _Gap(index + 1, line.replaceFirst(_bullet, ''));
      _out.gaps.add(gap);
      _open = gap;
    } else if (open != null) {
      open.text = '${open.text} ${line.trim()}';
    } else {
      _open = null;
    }
  }
}
