import 'dart:convert';

import 'package:agentctl/src/workspace/domain/host_profile.dart';
import 'package:agentctl/src/workspace/domain/platforms.dart';
import 'package:yaml/yaml.dart';

/// The platforms block of a host with a mac and a windows machine: tests on
/// both, web and linux builds local, windows built and walked on win.
const String kPlatformsYaml = '''
hosts:
  mac: {ssh: mac, shell: zsh, dir: Projects/smriti-mono/frontend}
  win: {ssh: win, shell: pwsh, dir: Projects/smriti-mono/frontend}
tests: [mac, win]
test_command: just test
builds:
  - {name: web, run: just build-gate web}
  - {name: windows, host: win, run: just build-gate windows}
route_walk: {host: win, run: just route-walk}
''';

PlatformsConfig platformsOf([String yaml = kPlatformsYaml]) =>
    parsePlatforms(loadYaml(yaml) as YamlMap);

HostProfile profileWithPlatforms([String yaml = kPlatformsYaml]) =>
    HostProfile(platforms: platformsOf(yaml));

/// The command an ssh argument runs: a pwsh invocation's `-EncodedCommand`
/// payload (base64 of UTF-16LE) is decoded back to the command text; any other
/// argument is returned as it is.
String remoteCommandText(Object? arg) {
  final String text = '$arg';
  const String flag = '-EncodedCommand ';
  final int at = text.indexOf(flag);
  if (at < 0) {
    return text;
  }
  final List<int> bytes = base64Decode(text.substring(at + flag.length).trim());
  return String.fromCharCodes(<int>[
    for (int i = 0; i + 1 < bytes.length; i += 2)
      bytes[i] | (bytes[i + 1] << 8),
  ]);
}
