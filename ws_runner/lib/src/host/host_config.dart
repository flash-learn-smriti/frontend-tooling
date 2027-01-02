import 'dart:io';

import 'package:meta/meta.dart';
import 'package:path/path.dart' as p;
import 'package:ws_runner/src/host/host_layout.dart';
import 'package:ws_runner/src/io/io_host_files.dart';
import 'package:ws_runner/src/workspace/host_files.dart';
import 'package:yaml/yaml.dart';

/// The file name of the host config, at the host root.
const String hostConfigFile = 'tooling.yaml';

/// The Dart SDK a host's workspace builds with.
enum HostSdk { flutter, dart }

/// A process `ws lint` runs next to the custom rules.
@immutable
class LintCheck {
  const LintCheck(this.name, this.executable, this.arguments);

  final String name;
  final String executable;
  final List<String> arguments;
}

/// `analytics:`: the catalogue ws syncs, its frozen lock and the app that
/// tests the catalogue.
@immutable
class AnalyticsConfig {
  const AnalyticsConfig({
    required this.catalogue,
    required this.frozen,
    required this.app,
    this.catalogueTest = 'test/app/analytics/analytics_catalogue_test.dart',
  });

  /// Root-relative path of the catalogue JSON.
  final String catalogue;

  /// Root-relative path of the frozen lock JSON.
  final String frozen;

  /// Root-relative directory of the app whose [catalogueTest] guards the sync.
  final String app;

  /// The catalogue's test, relative to [app].
  final String catalogueTest;
}

/// `agents_sync:`: where the generated `AGENTS.md` blocks live.
@immutable
class AgentsSyncConfig {
  const AgentsSyncConfig({required this.packagesDir, this.designDir});

  /// Members under it (ending in `/`) get generated blocks.
  final String packagesDir;

  /// The member whose `AGENTS.md` also holds the widget index.
  final String? designDir;
}

/// `lint.feature_anatomy:`.
@immutable
class FeatureAnatomyConfig {
  const FeatureAnatomyConfig({
    required this.glob,
    required this.requiredFiles,
    required this.scopeFile,
  });

  /// `packages/feature_*`: the directory prefix and the package-name prefix.
  final String glob;

  /// Files each feature holds, relative to it; `{package}` and `{feature}`
  /// stand for the package name and the part after the glob's name prefix.
  final List<String> requiredFiles;

  /// The scope file holding one `const String`, same placeholders.
  final String scopeFile;
}

/// `lint.ui_config:`.
@immutable
class UiConfigSettings {
  const UiConfigSettings({required this.file, required this.className});

  /// Root-relative path of the shared config class.
  final String file;
  final String className;
}

/// `lint.pure_entry:`.
@immutable
class PureEntryConfig {
  const PureEntryConfig({required this.entryPoints, required this.pureRoots});

  /// Files that must stay pure Dart.
  final List<String> entryPoints;

  /// Directories (ending in `/`) whose members' Dart must stay pure.
  final List<String> pureRoots;
}

/// `lint.notification_bypass:`.
@immutable
class NotificationBypassConfig {
  const NotificationBypassConfig({
    required this.owners,
    required this.repositoryClass,
    required this.overlayClass,
    required this.notifier,
  });

  /// Root-relative member directories allowed to bypass.
  final List<String> owners;
  final String repositoryClass;
  final String overlayClass;

  /// What code posts through instead, named in the message.
  final String notifier;
}

/// `lint:` of the host config. A rule whose required setting is `null` is
/// off for the host.
@immutable
class LintConfig {
  const LintConfig({
    this.checks = const <LintCheck>[],
    this.disabled = const <String>{},
    this.designWidgets,
    this.featureAnatomy,
    this.uiConfig,
    this.l10nAppFile,
    this.testSupport,
    this.pureEntry,
    this.promptDir,
    this.toolOnlyDependencies = const <String>{},
    this.notificationBypass,
    this.rawExceptionExempt = const <String>[],
    this.narrowEntryBarrels = const <String>[],
    this.ioNativeOnly = const <String>{},
    this.analysisIncludeExempt = const <String>[],
  });

  /// Processes run next to the rules; `analyze` is added by ws itself.
  final List<LintCheck> checks;

  /// Rule ids (with or without the `smriti/` prefix) that are off.
  final Set<String> disabled;

  /// `design_widgets`: the directory of the design system's widgets.
  final String? designWidgets;

  final FeatureAnatomyConfig? featureAnatomy;
  final UiConfigSettings? uiConfig;

  /// `l10n_delegates.app_file`.
  final String? l10nAppFile;

  /// `test_support`: the member holding shared test doubles.
  final String? testSupport;

  final PureEntryConfig? pureEntry;

  /// `prompt_stub.dir`: the directory of agent prompts (ending in `/`).
  final String? promptDir;

  /// `unused_dependency.tool_only`: dependencies that only tools use.
  final Set<String> toolOnlyDependencies;

  final NotificationBypassConfig? notificationBypass;

  /// `raw_exception.exempt`: member directories where raw exceptions pass.
  final List<String> rawExceptionExempt;

  /// `narrow_entry.barrels`: package-import URIs of wide barrels that
  /// `smriti/narrow-entry` flags outside their own package; empty turns the
  /// rule off for the host.
  final List<String> narrowEntryBarrels;

  /// `io_conditional.native_only`: package names where `dart:io` is fine.
  final Set<String> ioNativeOnly;

  /// `analysis_include.exempt`: member directories with a self-contained
  /// `analysis_options.yaml`.
  final List<String> analysisIncludeExempt;

  /// Whether the rule [id] is switched off by [disabled].
  bool isDisabled(String id) =>
      disabled.contains(id) || disabled.contains(id.split('/').last);
}

/// The host's `tooling.yaml`, the only place a host's paths and names reach
/// the tooling. Every key is optional; what is absent turns the feature that
/// needs it off.
@immutable
class HostConfig {
  const HostConfig({
    this.root = '',
    this.sdk = HostSdk.dart,
    this.memberRoots,
    this.packageRoots,
    this.appRoots,
    this.codegenCwdMember,
    this.secretsManifest,
    this.secretsOutDir,
    this.analytics,
    this.agentsSync,
    this.timings,
    this.criticalOperations,
    this.lint = const LintConfig(),
  });

  /// Reads `tooling.yaml` under [root]; a missing file is [empty] with
  /// [root] set, a malformed one throws [FormatException].
  factory HostConfig.load(
    String root, {
    HostFiles files = const IoHostFiles(),
  }) {
    final File file = files.file(p.join(root, hostConfigFile));
    if (!file.existsSync()) {
      return HostConfig(root: root, sdk: _detectSdk(root, files));
    }
    return HostConfig.parse(file.readAsStringSync(), root: root, files: files);
  }

  /// Parses [source], the text of a `tooling.yaml`.
  factory HostConfig.parse(
    String source, {
    String root = '',
    HostFiles files = const IoHostFiles(),
  }) {
    final Object? doc;
    try {
      doc = loadYaml(source);
    } on YamlException catch (e) {
      throw FormatException('$hostConfigFile: ${e.message}');
    }
    if (doc == null) {
      return HostConfig(root: root, sdk: _detectSdk(root, files));
    }
    final YamlMap map = _map(doc, hostConfigFile);
    final String? sdk = _string(map, 'sdk');
    final YamlMap? codegen = _optMap(map, 'codegen');
    final YamlMap? secrets = _optMap(map, 'secrets');
    final YamlMap? analytics = _optMap(map, 'analytics');
    final YamlMap? agents = _optMap(map, 'agents_sync');
    return HostConfig(
      root: root,
      sdk: _sdk(sdk, root, files),
      memberRoots: _strings(map, 'member_roots'),
      packageRoots: _strings(map, 'package_roots'),
      appRoots: _strings(map, 'app_roots'),
      secretsManifest: _optString(secrets, 'manifest'),
      secretsOutDir: _optString(secrets, 'out_dir'),
      codegenCwdMember: _optString(codegen, 'cwd_member'),
      analytics: _analytics(analytics),
      agentsSync: _agentsSync(agents),
      timings: _string(map, 'timings'),
      criticalOperations: _string(map, 'critical_operations'),
      lint: _lint(_optMap(map, 'lint')),
    );
  }

  /// A host with no config file.
  static const HostConfig empty = HostConfig();

  /// The host root the config was read from.
  final String root;
  final HostSdk sdk;

  /// `member_roots`: directories (ending in `/`) holding workspace members;
  /// `null` keeps [HostLayout]'s defaults.
  final List<String>? memberRoots;

  /// `package_roots`: directories holding reusable packages.
  final List<String>? packageRoots;

  /// `app_roots`: directories holding apps.
  final List<String>? appRoots;

  /// `codegen.cwd_member`: the root-relative workspace member to run the
  /// workspace build from, for builders that write relative to the working
  /// directory.
  final String? codegenCwdMember;

  /// `secrets.manifest`: root-relative path of the secretspec manifest.
  final String? secretsManifest;

  /// `secrets.out_dir`: root-relative directory `ws env-defines` writes the
  /// `<env>.json` dart-define files to.
  final String? secretsOutDir;
  final AnalyticsConfig? analytics;
  final AgentsSyncConfig? agentsSync;

  /// `timings`: root-relative path of the committed timings JSON.
  final String? timings;

  /// `critical_operations`: root-relative path of the committed list of
  /// operations that need a benchmark, read by `ws stats`.
  final String? criticalOperations;
  final LintConfig lint;

  /// Applies [memberRoots] and the design widgets to [HostLayout].
  void applyLayout() => HostLayout.apply(
    memberRoots: memberRoots,
    packageRoots: packageRoots,
    appRoots: appRoots,
    designWidgets: lint.designWidgets,
  );

  /// The root-relative [path] resolved under [root].
  String resolve(String path) => p.join(root, path);
}

HostSdk _sdk(String? sdk, String root, HostFiles files) => switch (sdk) {
  'flutter' => HostSdk.flutter,
  'dart' => HostSdk.dart,
  null => _detectSdk(root, files),
  _ => throw const FormatException('$hostConfigFile: sdk is flutter or dart'),
};

AnalyticsConfig? _analytics(YamlMap? m) {
  if (m == null) {
    return null;
  }
  return AnalyticsConfig(
    catalogue: _required(m, 'catalogue', 'analytics'),
    frozen: _required(m, 'frozen', 'analytics'),
    app: _required(m, 'app', 'analytics'),
    catalogueTest:
        _string(m, 'catalogue_test') ??
        const AnalyticsConfig(catalogue: '', frozen: '', app: '').catalogueTest,
  );
}

AgentsSyncConfig? _agentsSync(YamlMap? m) => m == null
    ? null
    : AgentsSyncConfig(
        packagesDir: _dir(_required(m, 'packages_dir', 'agents_sync')),
        designDir: _string(m, 'design_dir'),
      );

HostSdk _detectSdk(String root, HostFiles files) {
  if (root.isEmpty) {
    return HostSdk.dart;
  }
  final File pubspec = files.file(p.join(root, 'pubspec.yaml'));
  if (!pubspec.existsSync()) {
    return HostSdk.dart;
  }
  try {
    final Object? doc = loadYaml(pubspec.readAsStringSync());
    if (doc is! YamlMap) {
      return HostSdk.dart;
    }
    final List<String> pubspecs = _pubspecPaths(
      root,
      pubspec.path,
      doc['workspace'],
    );
    return pubspecs.any((String path) => _declaresFlutter(path, files))
        ? HostSdk.flutter
        : HostSdk.dart;
  } on YamlException {
    return HostSdk.dart;
  }
}

List<String> _pubspecPaths(
  String root,
  String rootPubspec,
  Object? workspace,
) => <String>[
  rootPubspec,
  if (workspace is YamlList)
    for (final Object? d in workspace) p.join(root, '$d', 'pubspec.yaml'),
];

final RegExp _flutterSdk = RegExp(r'sdk:\s*flutter\b');

bool _declaresFlutter(String path, HostFiles files) {
  final File file = files.file(path);
  return file.existsSync() && _flutterSdk.hasMatch(file.readAsStringSync());
}

LintConfig _lint(YamlMap? map) {
  if (map == null) {
    return const LintConfig();
  }
  final YamlMap? anatomy = _optMap(map, 'feature_anatomy');
  final YamlMap? ui = _optMap(map, 'ui_config');
  final YamlMap? l10n = _optMap(map, 'l10n_delegates');
  final YamlMap? pure = _optMap(map, 'pure_entry');
  final YamlMap? prompt = _optMap(map, 'prompt_stub');
  final YamlMap? unused = _optMap(map, 'unused_dependency');
  final YamlMap? bypass = _optMap(map, 'notification_bypass');
  final YamlMap? raw = _optMap(map, 'raw_exception');
  final YamlMap? narrow = _optMap(map, 'narrow_entry');
  final YamlMap? io = _optMap(map, 'io_conditional');
  final YamlMap? include = _optMap(map, 'analysis_include');
  final YamlMap? support = _optMap(map, 'duplicate_test_double');
  return LintConfig(
    checks: <LintCheck>[
      for (final Object? c in _list(map, 'checks'))
        _check(_map(c, 'lint.checks entry')),
    ],
    disabled: _listOf(map, 'disabled').toSet(),
    designWidgets: _string(map, 'design_widgets'),
    featureAnatomy: _featureAnatomy(anatomy),
    uiConfig: _uiConfig(ui),
    l10nAppFile: _optString(l10n, 'app_file'),
    testSupport: _optString(support, 'package'),
    pureEntry: _pureEntry(pure),
    promptDir: _optString(prompt, 'dir'),
    toolOnlyDependencies: _setOf(unused, 'tool_only'),
    notificationBypass: _notificationBypass(bypass),
    rawExceptionExempt: _listOf(raw, 'exempt'),
    narrowEntryBarrels: _listOf(narrow, 'barrels'),
    ioNativeOnly: _setOf(io, 'native_only'),
    analysisIncludeExempt: _listOf(include, 'exempt'),
  );
}

FeatureAnatomyConfig? _featureAnatomy(YamlMap? m) => m == null
    ? null
    : FeatureAnatomyConfig(
        glob: _required(m, 'glob', 'lint.feature_anatomy'),
        requiredFiles: _listOf(m, 'required_files'),
        scopeFile: _required(m, 'scope_file', 'lint.feature_anatomy'),
      );

UiConfigSettings? _uiConfig(YamlMap? m) => m == null
    ? null
    : UiConfigSettings(
        file: _required(m, 'file', 'lint.ui_config'),
        className: _required(m, 'class', 'lint.ui_config'),
      );

PureEntryConfig? _pureEntry(YamlMap? m) => m == null
    ? null
    : PureEntryConfig(
        entryPoints: _listOf(m, 'entry_points'),
        pureRoots: _listOf(m, 'pure_roots').map(_dir).toList(),
      );

NotificationBypassConfig? _notificationBypass(YamlMap? m) => m == null
    ? null
    : NotificationBypassConfig(
        owners: _listOf(m, 'owners'),
        repositoryClass: _required(
          m,
          'repository_class',
          'lint.notification_bypass',
        ),
        overlayClass: _required(m, 'overlay_class', 'lint.notification_bypass'),
        notifier: _required(m, 'notifier', 'lint.notification_bypass'),
      );

LintCheck _check(YamlMap m) {
  final String name = _required(m, 'name', 'lint.checks entry');
  final Object? command = m['command'];
  final List<String> words = command is YamlList
      ? <String>[for (final Object? w in command) '$w']
      : command is String
      ? command.trim().split(RegExp(r'\s+'))
      : throw FormatException(
          '$hostConfigFile: lint.checks `$name` needs a command',
        );
  if (words.isEmpty || words.first.isEmpty) {
    throw FormatException(
      '$hostConfigFile: lint.checks `$name` needs a command',
    );
  }
  return LintCheck(name, words.first, words.skip(1).toList());
}

String _dir(String path) => path.endsWith('/') ? path : '$path/';

YamlMap _map(Object? v, String where) => v is YamlMap
    ? v
    : throw FormatException('$hostConfigFile: $where is a map');

YamlMap? _optMap(YamlMap m, String key) =>
    m[key] == null ? null : _map(m[key], key);

String? _string(YamlMap m, String key) {
  final Object? v = m[key];
  if (v == null) {
    return null;
  }
  return v is String
      ? v
      : throw FormatException('$hostConfigFile: $key is text');
}

String _required(YamlMap m, String key, String section) =>
    _string(m, key) ??
    (throw FormatException('$hostConfigFile: $section.$key is required'));

List<Object?> _list(YamlMap m, String key) {
  final Object? v = m[key];
  if (v == null) {
    return const <Object?>[];
  }
  return v is YamlList
      ? v.toList()
      : throw FormatException('$hostConfigFile: $key is a list');
}

List<String>? _strings(YamlMap m, String key) => m[key] == null
    ? null
    : <String>[for (final Object? e in _list(m, key)) '$e'];

String? _optString(YamlMap? m, String key) =>
    m == null ? null : _string(m, key);

List<String> _listOf(YamlMap? m, String key) =>
    m == null ? const <String>[] : _strings(m, key) ?? const <String>[];

Set<String> _setOf(YamlMap? m, String key) =>
    m == null ? const <String>{} : _listOf(m, key).toSet();
