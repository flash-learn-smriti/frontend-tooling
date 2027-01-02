import 'package:meta/meta.dart';

/// The host's directory layout the path-based lint rules read: which
/// top-level directories hold workspace members and where the design widgets
/// live. Set once per run from `HostConfig`; the defaults are the common
/// `apps/` and `packages/` roots.
// ponytail: process-wide state; a run lints one host, so [apply] is called
// once before the rules run.
class HostLayout {
  const HostLayout._();

  static List<String> _packageRoots = const <String>['packages/'];
  static List<String> _appRoots = const <String>['apps/'];
  static List<String>? _memberRoots;
  static String? _designWidgets;
  static RegExp? _presentation;
  static RegExp? _appLib;
  static RegExp? _designWidgetsPattern;
  static final Map<String, RegExp> _cache = <String, RegExp>{};
  static RegExp? _memberLib;
  static RegExp? _memberSource;
  static RegExp? _memberConfig;

  /// The top-level directories (each ending in `/`) holding members.
  static List<String> get memberRoots =>
      _memberRoots ?? <String>[..._appRoots, ..._packageRoots];

  /// The app and package roots: where a member's `lib/` and `test/` are linted.
  static List<String> get codeRoots => <String>[..._appRoots, ..._packageRoots];

  /// The directories (ending in `/`) holding reusable packages.
  static List<String> get packageRoots => _packageRoots;

  /// The directories (ending in `/`) holding apps.
  static List<String> get appRoots => _appRoots;

  /// The directory (ending in `/`) of the design system's widgets, or `null`.
  static String? get designWidgets => _designWidgets;

  /// Replaces the layout; a root missing its trailing `/` gets one.
  static void apply({
    List<String>? memberRoots,
    List<String>? packageRoots,
    List<String>? appRoots,
    String? designWidgets,
  }) {
    List<String> dirs(List<String> roots) => <String>[
      for (final String r in roots) _dir(r),
    ];
    _packageRoots = dirs(packageRoots ?? const <String>['packages/']);
    _appRoots = dirs(appRoots ?? const <String>['apps/']);
    _memberRoots = memberRoots == null ? null : dirs(memberRoots);
    _designWidgets = designWidgets == null ? null : _dir(designWidgets);
    _presentation = _appLib = _designWidgetsPattern = null;
    _memberLib = _memberSource = _memberConfig = null;
    _cache.clear();
  }

  /// Back to the defaults.
  @visibleForTesting
  static void reset() => apply();

  /// Whether the root-relative [path] starts under a member root.
  static bool inMemberRoot(String path) => memberRoots.any(path.startsWith);

  /// `<root>/<member>/lib/(**/)presentation/**.dart` under a member root.
  static RegExp get presentation => _presentation ??= RegExp(
    '^(?:${_alternation(codeRoots)})[^/]+/lib/(.+/)?presentation/.+\\.dart\$',
  );

  /// `<root>/<member>/lib/**.dart` under a member root.
  static RegExp get appLib => _appLib ??= RegExp(
    '^(?:${_alternation(codeRoots)})[^/]+/lib/.+\\.dart\$',
  );

  /// `<root>/<member>/lib/**.dart`: group 1 is the member directory, group 2
  /// its name.
  static RegExp get memberLib => _memberLib ??= RegExp(
    '^((?:${_alternation(codeRoots)})([^/]+))/lib/.+\\.dart\$',
  );

  /// `<root>/<member>/(lib|test)/**.dart`: group 1 is the member directory,
  /// group 3 `lib` or `test`.
  static RegExp get memberSource => _memberSource ??= RegExp(
    '^((?:${_alternation(codeRoots)})([^/]+))/(lib|test)/.+\\.dart\$',
  );

  /// `<root>/<member>/test/support/`.
  static RegExp get memberTestSupport => _cache.putIfAbsent(
    'ts',
    () => RegExp('^(?:${_alternation(memberRoots)})[^/]+/test/support/'),
  );

  /// `<root>/<member>/lib/src/config/`.
  static RegExp get memberConfigDir => _memberConfig ??= RegExp(
    '^(?:${_alternation(codeRoots)})[^/]+/lib/src/config/',
  );

  /// Dart under [designWidgets], or `null` when the host has none.
  static RegExp? get designWidgetsPattern {
    final String? dir = _designWidgets;
    return dir == null
        ? null
        : _designWidgetsPattern ??= RegExp('^${RegExp.escape(dir)}.+\\.dart\$');
  }

  /// `^(<member>)/<tail>` over every directory that may hold a member:
  /// `apps/`, `packages/`, `tool/` and [memberRoots], where `''` is the host
  /// root itself. Group 1 is the member directory; [tail] is a regular
  /// expression.
  static RegExp anyMember(String tail) => _cache.putIfAbsent(
    'm:$tail',
    () => RegExp(
      '^((?:${_alternation(<String>['apps/', 'packages/', 'tool/', ...memberRoots])})[^/]+)/$tail',
    ),
  );

  /// `^(<package root><name>)/<tail>`: group 1 is the package directory;
  /// [tail] is a regular expression.
  static RegExp packagePattern(String tail) => _cache.putIfAbsent(
    'p:$tail',
    () => RegExp('^((?:${_alternation(_packageRoots)})[^/]+)/$tail'),
  );

  /// `^(<app root><name>)/<tail>`.
  static RegExp appPattern(String tail) => _cache.putIfAbsent(
    'a:$tail',
    () => RegExp('^((?:${_alternation(_appRoots)})[^/]+)/$tail'),
  );

  static String _alternation(List<String> roots) =>
      roots.map(RegExp.escape).join('|');
}

String _dir(String path) =>
    path.isEmpty || path.endsWith('/') ? path : '$path/';
