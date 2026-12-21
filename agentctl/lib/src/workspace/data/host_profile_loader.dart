import 'dart:io';
import 'dart:isolate';

import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/workspace/domain/host_profile.dart';
import 'package:path/path.dart' as p;
import 'package:ws_runner/ws_runner.dart' show HostConfig, HostSdk;
import 'package:yaml/yaml.dart';

const String agentctlHomeEnvironment = 'AGENTCTL_HOME';

const String agentctlRootEnvironment = 'AGENTCTL_ROOT';

String resolveAgentctlHome(Map<String, String> environment) {
  final String? given = environment[agentctlHomeEnvironment];
  if (given != null && given.isNotEmpty) {
    return _real(p.absolute(given));
  }
  final Uri? lib = Isolate.resolvePackageUriSync(
    Uri.parse('package:agentctl/agentctl.dart'),
  );
  if (lib != null) {
    return _real(p.dirname(p.dirname(lib.toFilePath())));
  }
  final String script = Platform.script.toFilePath();
  if (script.endsWith('.dart')) {
    return _real(p.dirname(p.dirname(script)));
  }
  throw GateError(
    "cannot locate agentctl's own directory: set $agentctlHomeEnvironment",
  );
}

HostProfile loadHostProfile({
  required String hostRoot,
  required String agentctlHome,
}) {
  final HostConfig host;
  try {
    host = HostConfig.load(hostRoot);
  } on FormatException catch (e) {
    throw GateError(e.message);
  }
  final YamlMap section = _section(
    p.join(hostRoot, 'tooling.yaml'),
    'agentctl',
  );
  final YamlMap paths = _section(p.join(agentctlHome, 'config.yaml'), 'paths');
  final String root = _real(hostRoot);

  String within(String path) {
    final String abs = p.normalize(p.absolute(path));
    return p.isWithin(root, abs) ? p.relative(abs, from: root) : abs;
  }

  String fromHome(String rel) => within(p.join(agentctlHome, rel));
  String text(YamlMap m, String key, String fallback) {
    final Object? v = m[key];
    return v == null ? fallback : '$v';
  }

  const HostProfile base = HostProfile();
  final YamlMap? env = section['env'] is YamlMap
      ? section['env'] as YamlMap
      : null;
  final Object? recipes = section['recipes'];
  final HostSdk sdk = host.sdk;
  try {
    return HostProfile(
      sdk: sdk,
      baseBranch: text(section, 'base_branch', base.baseBranch),
      branchPrefix: text(section, 'branch_prefix', base.branchPrefix),
      selfHosting: section['self_hosting'] == true,
      agentctlDir: within(agentctlHome),
      specsDir: text(section, 'specs_dir', base.specsDir),
      vaultDir: text(section, 'vault_dir', base.vaultDir),
      vaultFolders: _strings(section['vault_folders'])?.toSet(),
      milestonesDir: text(section, 'milestones_dir', base.milestonesDir),
      lessonsDir: paths['lessons'] == null
          ? base.lessonsDir
          : fromHome('${paths['lessons']}'),
      specTemplatesDir: paths['spec_templates'] == null
          ? base.specTemplatesDir
          : fromHome('${paths['spec_templates']}'),
      versionPubspec: section['version_pubspec'] as String?,
      protectedPaths: _strings(section['protected']) ?? base.protectedPaths,
      assetDirs: _strings(section['asset_dirs']) ?? const <String>[],
      env: env == null
          ? null
          : EnvLayout(
              dir: text(env, 'dir', ''),
              tlsDir: env['tls_dir'] as String?,
              generated: env['generated'] as String?,
              source: env['source'] as String?,
            ),
      testSupportLib: section['test_support_lib'] as String?,
      testingGuide: section['testing_guide'] as String?,
      recipes: recipes is YamlMap ? Recipes.forSdk(sdk).merge(recipes) : null,
      codegenEnv: <String, String>{
        if (section['codegen_env'] is YamlMap)
          for (final MapEntry<Object?, Object?> e
              in (section['codegen_env'] as YamlMap).entries)
            '${e.key}': '${e.value}',
      },
      nativeAssets: section['native_assets'] as bool?,
      nativeAssetsHint: section['native_assets_hint'] as String?,
      uiRoots: _strings(section['ui_roots']) ?? const <String>[],
      importBoundaries: section['import_boundaries'] as String?,
      motionSkip: _strings(section['motion_skip']) ?? const <String>[],
      configOverrides: <String, Object?>{
        for (final String key in _configKeys)
          if (section.containsKey(key)) key: section[key],
      },
    );
  } on FormatException catch (e) {
    throw GateError('tooling.yaml: ${e.message}');
  }
}

const List<String> _configKeys = <String>[
  'board',
  'steps_per_day',
  'budgets',
  'ladder',
  'roles',
  'forbid_global',
];

YamlMap _section(String file, String key) {
  final File f = File(file);
  if (!f.existsSync()) {
    return YamlMap();
  }
  final Object? doc;
  try {
    doc = loadYaml(f.readAsStringSync());
  } on YamlException catch (e) {
    throw GateError('$file: ${e.message}');
  }
  final Object? v = doc is YamlMap ? doc[key] : null;
  return v is YamlMap ? v : YamlMap();
}

List<String>? _strings(Object? v) =>
    v is YamlList ? <String>[for (final Object? e in v) '$e'] : null;

String _real(String path) {
  try {
    return Directory(path).resolveSymbolicLinksSync();
  } on FileSystemException {
    return p.normalize(path);
  }
}
