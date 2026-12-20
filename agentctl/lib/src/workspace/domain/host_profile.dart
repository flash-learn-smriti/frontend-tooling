import 'package:ws_runner/ws_runner.dart' show HostLayout, HostSdk;

class Recipe {
  const Recipe(this.words);

  factory Recipe.parse(Object? raw, String where) {
    final List<String> words = switch (raw) {
      final String s => s.trim().split(RegExp(r'\s+')),
      final List<Object?> l => <String>[for (final Object? w in l) '$w'],
      _ => throw FormatException('$where is a command'),
    };
    if (words.isEmpty || words.first.isEmpty) {
      throw FormatException('$where is a command');
    }
    return Recipe(words);
  }

  final List<String> words;

  String get executable => words.first;
  List<String> get arguments => words.skip(1).toList();

  @override
  String toString() => words.join(' ');
}

class Recipes {
  const Recipes({
    required this.deps,
    this.codegen,
    this.format,
    this.lint,
    this.test,
    this.benchBaseline,
  });

  factory Recipes.forSdk(HostSdk sdk) => switch (sdk) {
    HostSdk.flutter => const Recipes(
      deps: Recipe(<String>['flutter', 'pub', 'get']),
      codegen: Recipe(<String>['just', 'codegen']),
      format: Recipe(<String>['just', 'format']),
      lint: Recipe(<String>['just', 'lint']),
      test: Recipe(<String>['just', 'test']),
      benchBaseline: Recipe(<String>['just', 'bench-baseline']),
    ),
    HostSdk.dart => const Recipes(
      deps: Recipe(<String>['dart', 'pub', 'get']),
      format: Recipe(<String>['dart', 'format', '.']),
      lint: Recipe(<String>['dart', 'analyze', '--fatal-infos']),
      test: Recipe(<String>['dart', 'test']),
    ),
  };

  final Recipe deps;
  final Recipe? codegen;
  final Recipe? format;
  final Recipe? lint;
  final Recipe? test;
  final Recipe? benchBaseline;

  Recipes merge(Map<Object?, Object?> raw) {
    Recipe? pick(String key, Recipe? base) {
      if (!raw.containsKey(key)) {
        return base;
      }
      final Object? v = raw[key];
      return v == null || v == 'none'
          ? null
          : Recipe.parse(v, 'agentctl.recipes.$key');
    }

    return Recipes(
      deps: pick('deps', deps) ?? deps,
      codegen: pick('codegen', codegen),
      format: pick('format', format),
      lint: pick('lint', lint),
      test: pick('test', test),
      benchBaseline: pick('bench_baseline', benchBaseline),
    );
  }
}

class EnvLayout {
  const EnvLayout({
    required this.dir,
    this.tlsDir,
    this.generated,
    this.source,
  });

  final String dir;
  final String? tlsDir;

  final String? generated;

  final String? source;
}

class HostProfile {
  const HostProfile({
    this.sdk = HostSdk.flutter,
    this.baseBranch = 'dev',
    this.branchPrefix = 'feat-',
    this.selfHosting = false,
    this.agentctlDir = 'tool/agentctl',
    this.specsDir = 'docs/specs',
    this.vaultDir = 'docs',
    this.vaultFolders,
    this.milestonesDir = 'docs/milestones',
    this.lessonsDir = 'docs/lessons',
    this.specTemplatesDir = 'docs/_templates',
    this.versionPubspec = 'apps/smriti/pubspec.yaml',
    this.protectedPaths = defaultProtectedPaths,
    this.assetDirs = const <String>['apps/smriti/assets'],
    this.env = const EnvLayout(
      dir: 'packages/core/env',
      tlsDir: 'apps/smriti/tls',
      generated: 'packages/core/lib/src/config/env/env.g.dart',
      source: 'packages/core/lib/src/config/env/env.dart',
    ),
    this.testSupportLib = 'packages/test_support/lib',
    this.testingGuide = 'docs/guides/testing.md',
    this.recipes,
    this.configOverrides = const <String, Object?>{},
    this.codegenEnv = const <String, String>{},
    this.importBoundaries = 'tool/check_import_boundaries.sh',
    this.uiRoots = const <String>['packages/design/lib/'],
    this.nativeAssets,
    this.nativeAssetsHint,
    this.motionSkip = const <String>['apps/smriti/lib/dev/'],
  });

  static const List<String> defaultProtectedPaths = <String>[
    'tool',
    '.claude',
    '.github',
    'docs',
    'justfile',
    'CLAUDE.md',
    'AGENTS.md',
    'melos.yaml',
    'analysis_options.yaml',
    'pubspec.yaml',
  ];

  static HostProfile current = const HostProfile();

  static void reset() => current = const HostProfile();

  final HostSdk sdk;

  final String baseBranch;
  final String branchPrefix;

  final bool selfHosting;

  final String agentctlDir;
  final String specsDir;
  final String vaultDir;
  final String milestonesDir;

  final Set<String>? vaultFolders;

  final String lessonsDir;
  final String specTemplatesDir;

  final String? versionPubspec;

  final List<String> protectedPaths;

  final List<String> assetDirs;
  final EnvLayout? env;
  final String? testSupportLib;

  final String? testingGuide;
  final Recipes? recipes;

  final Map<String, Object?> configOverrides;

  final Map<String, String> codegenEnv;

  final String? importBoundaries;

  final List<String> uiRoots;

  final bool? nativeAssets;
  final String? nativeAssetsHint;

  bool get seedsNativeAssets => nativeAssets ?? usesFlutter;

  final List<String> motionSkip;

  Recipes get commands => recipes ?? Recipes.forSdk(sdk);

  bool get usesFlutter => sdk == HostSdk.flutter;

  String get wsRunnerDir => '${_parent(agentctlDir)}ws_runner';

  String agentctlPath(String rel) => '$agentctlDir/$rel';

  List<String> wsArgs(List<String> args) => <String>[
    'run',
    '$wsRunnerDir/bin/ws.dart',
    ...args,
  ];

  String get specTemplate => '$specTemplatesDir/spec_requirements.md';

  bool inAgentctl(String path) =>
      path == agentctlDir || path.startsWith('$agentctlDir/');

  bool inPackages(String path, {bool selfHosting = false}) =>
      HostLayout.codeRoots.any(path.startsWith) ||
      (selfHosting && path.startsWith('$agentctlDir/'));

  HostProfile copyWith({
    HostSdk? sdk,
    String? baseBranch,
    String? agentctlDir,
    List<String>? protectedPaths,
    bool? selfHosting,
    Recipes? recipes,
  }) => HostProfile(
    sdk: sdk ?? this.sdk,
    baseBranch: baseBranch ?? this.baseBranch,
    branchPrefix: branchPrefix,
    selfHosting: selfHosting ?? this.selfHosting,
    agentctlDir: agentctlDir ?? this.agentctlDir,
    specsDir: specsDir,
    vaultDir: vaultDir,
    vaultFolders: vaultFolders,
    milestonesDir: milestonesDir,
    lessonsDir: lessonsDir,
    specTemplatesDir: specTemplatesDir,
    versionPubspec: versionPubspec,
    protectedPaths: protectedPaths ?? this.protectedPaths,
    assetDirs: assetDirs,
    env: env,
    testSupportLib: testSupportLib,
    testingGuide: testingGuide,
    recipes: recipes ?? this.recipes,
    configOverrides: configOverrides,
    codegenEnv: codegenEnv,
    importBoundaries: importBoundaries,
    uiRoots: uiRoots,
    nativeAssets: nativeAssets,
    nativeAssetsHint: nativeAssetsHint,
    motionSkip: motionSkip,
  );
}

String _parent(String dir) {
  final int i = dir.lastIndexOf('/');
  return i < 0 ? '' : dir.substring(0, i + 1);
}
