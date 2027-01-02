import 'dart:io';
import 'dart:isolate';

import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/workspace/domain/host_profile.dart';
import 'package:agentctl/src/workspace/domain/platforms.dart';
import 'package:path/path.dart' as p;
import 'package:ws_runner/ws_runner.dart' show HostConfig;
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
  final HostConfig host = _hostConfig(hostRoot);
  final String file = p.join(hostRoot, 'tooling.yaml');
  final YamlMap section = _section(file, 'agentctl');
  final YamlMap secrets = _section(file, 'secrets');
  final String agentctlDir = _within(_real(hostRoot), agentctlHome);
  try {
    return _profileOf(host, section, secrets, agentctlDir);
  } on FormatException catch (e) {
    throw GateError('tooling.yaml: ${e.message}');
  }
}

HostConfig _hostConfig(String hostRoot) {
  try {
    return HostConfig.load(hostRoot);
  } on FormatException catch (e) {
    throw GateError(e.message);
  }
}

String _within(String root, String path) {
  final String abs = _real(p.absolute(path));
  return p.isWithin(root, abs)
      ? p.posix.joinAll(p.split(p.relative(abs, from: root)))
      : abs;
}

String _text(YamlMap m, String key, String fallback) {
  final Object? v = m[key];
  return v == null ? fallback : '$v';
}

HostProfile _profileOf(
  HostConfig host,
  YamlMap section,
  YamlMap secrets,
  String agentctlDir,
) {
  const HostProfile base = HostProfile();
  final Object? recipes = section['recipes'];
  final String? secretsManifest = secrets['manifest'] as String?;
  final Object? platforms = section['platforms'];
  return HostProfile(
    sdk: host.sdk,
    syncsAgentDocs: host.agentsSync != null,
    baseBranch: _text(section, 'base_branch', base.baseBranch),
    branchPrefix: _text(section, 'branch_prefix', base.branchPrefix),
    selfHosting: section['self_hosting'] == true,
    agentctlDir: agentctlDir,
    specsDir: _text(section, 'specs_dir', base.specsDir),
    vaultDir: _text(section, 'vault_dir', base.vaultDir),
    vaultFolders: _strings(section['vault_folders'])?.toSet(),
    externalNotes:
        _strings(section['external_notes'])?.toSet() ?? const <String>{},
    milestonesDir: _text(section, 'milestones_dir', base.milestonesDir),
    lessonsDir: _text(section, 'lessons_dir', base.lessonsDir),
    specTemplatesDir: _text(section, 'templates_dir', base.specTemplatesDir),
    versionPubspec: section['version_pubspec'] as String?,
    protectedPaths: _strings(section['protected']) ?? base.protectedPaths,
    assetDirs: _strings(section['asset_dirs']) ?? const <String>[],
    tlsDir: section['tls_dir'] as String?,
    secretsManifest: secretsManifest,
    secretsProfile: secretsManifest == null
        ? null
        : _text(secrets, 'profile', 'dev'),
    testSupportLib: section['test_support_lib'] as String?,
    testingGuide: section['testing_guide'] as String?,
    recipes: recipes is YamlMap
        ? Recipes.forSdk(host.sdk).merge(recipes)
        : null,
    nativeAssets: section['native_assets'] as bool?,
    nativeAssetsHint: section['native_assets_hint'] as String?,
    uiRoots: _strings(section['ui_roots']) ?? const <String>[],
    importBoundaries: section['import_boundaries'] as String?,
    motionSkip: _strings(section['motion_skip']) ?? const <String>[],
    platforms: platforms is YamlMap ? parsePlatforms(platforms) : null,
    configOverrides: <String, Object?>{
      for (final String key in _configKeys)
        if (section.containsKey(key)) key: section[key],
    },
  );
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
