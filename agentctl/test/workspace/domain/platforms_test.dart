import 'dart:convert';

import 'package:agentctl/src/workspace/domain/platforms.dart';
import 'package:test/test.dart';
import 'package:yaml/yaml.dart';

const String _full = '''
hosts:
  mac: {ssh: mac, shell: zsh, dir: Projects/smriti-mono/frontend}
  win: {ssh: win, shell: pwsh, dir: Projects/smriti-mono/frontend}
tests: [mac, win]
test_command: just test
builds:
  - {name: web, run: just build-gate web}
  - {name: linux, run: just build-gate linux}
  - {name: android, run: just build-gate android}
  - {name: windows, host: win, run: just build-gate windows}
route_walk: {host: win, run: just route-walk}
''';

PlatformsConfig _parse(String yaml) =>
    parsePlatforms(loadYaml(yaml) as YamlMap);

const PlatformHost _mac = PlatformHost(
  name: 'mac',
  ssh: 'mac',
  shell: RemoteShell.zsh,
  dir: 'Projects/smriti-mono/frontend',
);

const PlatformHost _win = PlatformHost(
  name: 'win',
  ssh: 'win',
  shell: RemoteShell.pwsh,
  dir: 'Projects/smriti-mono/frontend',
);

/// A command with every character the quoting must survive.
const String _tricky = r'''echo "$HOME" && echo 'it's' && echo `date` $x''';

/// Decodes the UTF-16LE base64 of a pwsh `-EncodedCommand`.
String _decodePwsh(String base64Text) {
  final List<int> bytes = base64Decode(base64Text);
  final List<int> units = <int>[
    for (int i = 0; i + 1 < bytes.length; i += 2)
      bytes[i] | (bytes[i + 1] << 8),
  ];
  return String.fromCharCodes(units);
}

/// Undoes POSIX single-quote escaping: the whole text is `'...'` and each
/// embedded `'` was written as `'\''`.
String _unquoteZsh(String quoted) {
  expect(quoted, startsWith("'"));
  expect(quoted, endsWith("'"));
  return quoted.substring(1, quoted.length - 1).replaceAll(r"'\''", "'");
}

void main() {
  group('parsePlatforms', () {
    test('reads hosts, tests, builds and the route walk', () {
      final PlatformsConfig c = _parse(_full);

      expect(c.hosts.keys.toList(), <String>['mac', 'win']);
      expect(c.hosts['win']!.ssh, 'win');
      expect(c.hosts['win']!.shell, RemoteShell.pwsh);
      expect(c.hosts['win']!.dir, 'Projects/smriti-mono/frontend');
      expect(c.hosts['mac']!.shell, RemoteShell.zsh);
      expect(c.tests, <String>['mac', 'win']);
      expect(c.testCommand, 'just test');
      expect(c.builds.map((PlatformCommand b) => b.name).toList(), <String>[
        'web',
        'linux',
        'android',
        'windows',
      ]);
      expect(c.builds[0].run, 'just build-gate web');
      expect(c.builds[0].host, isNull);
      expect(c.builds[3].host?.name, 'win');
      expect(c.builds[3].run, 'just build-gate windows');
      expect(c.routeWalks.single.run, 'just route-walk');
      expect(c.routeWalks.single.host?.name, 'win');
    });

    test('test_command defaults to deps, codegen, then the tests, and the '
        'route walk may be absent', () {
      final PlatformsConfig c = _parse('hosts: {}\ntests: []\nbuilds: []\n');

      expect(c.testCommand, 'just deps && just codegen && just test');
      expect(c.tests, isEmpty);
      expect(c.builds, isEmpty);
      expect(c.routeWalks, isEmpty);
    });

    test('an explicit test_command is kept verbatim', () {
      expect(
        _parse('hosts: {}\ntests: []\nbuilds: []\ntest_command: just test\n')
            .testCommand,
        'just test',
      );
    });

    test('an empty test_command is a FormatException that names the key', () {
      expect(
        () => _parse("hosts: {}\ntests: []\nbuilds: []\ntest_command: ''\n"),
        throwsA(
          isA<FormatException>().having(
            (FormatException e) => e.message,
            'message',
            'platforms.test_command is required',
          ),
        ),
      );
    });

    test('builds and the route walk keep their configured run verbatim, with '
        'no deps or codegen step added', () {
      final PlatformsConfig c = _parse('''
hosts:
  win: {ssh: win, shell: pwsh, dir: d}
builds:
  - {name: web, run: just build-gate web}
  - {name: windows, host: win, run: just build-gate windows}
route_walk: {host: win, run: just route-walk}
''');

      expect(c.builds.map((PlatformCommand b) => b.run).toList(), <String>[
        'just build-gate web',
        'just build-gate windows',
      ]);
      expect(c.routeWalks.single.run, 'just route-walk');
    });

    test('a list of route walks keeps each host and run in order', () {
      final PlatformsConfig c = _parse('''
hosts:
  mac: {ssh: mac, shell: zsh, dir: d}
  win: {ssh: win, shell: pwsh, dir: d}
route_walk:
  - {host: win, run: just route-walk}
  - {host: mac, run: just SIZES=desktop route-walk}
''');

      expect(
        c.routeWalks.map((PlatformCommand w) => (w.host?.name, w.run)),
        <(String?, String)>[
          ('win', 'just route-walk'),
          ('mac', 'just SIZES=desktop route-walk'),
        ],
      );
    });

    test('named web route walk keeps its name and command', () {
      final PlatformsConfig c = _parse('''
hosts: {}
route_walk: {name: web, run: just SIZES=desktop route-walk-web}
''');

      expect(c.routeWalks.single.name, 'web');
      expect(c.routeWalks.single.run, 'just SIZES=desktop route-walk-web');
      expect(c.routeWalks.single.host, isNull);
    });

    test('explicit and implicit labels cannot collide across hosts', () {
      for (final String walks in <String>[
        '''  - {name: web, host: mac, run: just web}
  - {host: web, run: just desktop}
''',
        '''  - {host: web, run: just desktop}
  - {name: web, host: mac, run: just web}
''',
      ]) {
        expect(
          () => _parse('''
hosts:
  mac: {ssh: mac, shell: zsh, dir: d}
  web: {ssh: web, shell: zsh, dir: d}
route_walk:
$walks'''),
          throwsA(
            isA<FormatException>().having(
              (FormatException e) => e.message,
              'message',
              'platforms.route_walk has duplicate check web',
            ),
          ),
        );
      }
    });

    test('explicit empty or null route walk name is invalid', () {
      for (final String name in <String>["''", "'   '", 'null']) {
        expect(
          () => _parse('route_walk: {name: $name, run: just web}\n'),
          throwsA(
            isA<FormatException>().having(
              (FormatException e) => e.message,
              'message',
              'platforms.route_walk.name is required',
            ),
          ),
        );
      }
    });

    test('named route walks still reject duplicate hosts', () {
      expect(
        () => _parse('''
hosts: {}
route_walk:
  - {name: web, run: just route-walk-web}
  - {name: desktop, run: just route-walk}
'''),
        throwsFormatException,
      );
    });

    test('two route walks on one host is a FormatException', () {
      expect(
        () => _parse(
          'hosts: {win: {ssh: win, shell: pwsh, dir: d}}\n'
          'route_walk:\n'
          '  - {host: win, run: just route-walk}\n'
          '  - {host: win, run: just route-walk}\n',
        ),
        throwsFormatException,
      );
    });

    test('a tests entry that names no declared host is a FormatException', () {
      expect(
        () => _parse('hosts: {}\ntests: [win]\nbuilds: []\n'),
        throwsFormatException,
      );
    });

    test('a build whose host is not declared is a FormatException', () {
      expect(
        () => _parse(
          'hosts: {}\ntests: []\n'
          'builds:\n  - {name: windows, host: win, run: just build-gate windows}\n',
        ),
        throwsFormatException,
      );
    });

    test('a route walk whose host is not declared is a FormatException', () {
      expect(
        () => _parse(
          'hosts: {}\ntests: []\nbuilds: []\n'
          'route_walk: {host: win, run: just route-walk}\n',
        ),
        throwsFormatException,
      );
    });

    test('a build entry without run is a FormatException', () {
      expect(
        () => _parse('hosts: {}\ntests: []\nbuilds:\n  - {name: web}\n'),
        throwsFormatException,
      );
    });

    test('a route walk without run is a FormatException', () {
      expect(
        () => _parse(
          'hosts: {win: {ssh: win, shell: pwsh, dir: d}}\ntests: []\n'
          'builds: []\nroute_walk: {host: win}\n',
        ),
        throwsFormatException,
      );
    });

    test('a host shell other than zsh or pwsh is a FormatException', () {
      expect(
        () => _parse(
          'hosts: {mac: {ssh: mac, shell: bash, dir: d}}\ntests: []\nbuilds: []\n',
        ),
        throwsFormatException,
      );
    });

    test('a host without dir is a FormatException that names the key', () {
      expect(
        () => _parse(
          'hosts: {mac: {ssh: mac, shell: zsh}}\ntests: []\nbuilds: []\n',
        ),
        throwsA(
          isA<FormatException>().having(
            (FormatException e) => e.message,
            'message',
            'platforms.hosts.mac.dir is required',
          ),
        ),
      );
    });

    test('a blank ssh destination counts as missing', () {
      expect(
        () => _parse(
          'hosts: {mac: {ssh: " ", shell: zsh, dir: d}}\ntests: []\nbuilds: []\n',
        ),
        throwsA(
          isA<FormatException>().having(
            (FormatException e) => e.message,
            'message',
            'platforms.hosts.mac.ssh is required',
          ),
        ),
      );
    });

    test('a bad host shell names the host and the value it was given', () {
      expect(
        () => _parse(
          'hosts: {mac: {ssh: mac, shell: bash, dir: d}}\ntests: []\nbuilds: []\n',
        ),
        throwsA(
          isA<FormatException>().having(
            (FormatException e) => e.message,
            'message',
            'platforms.hosts.mac.shell must be zsh or pwsh, not "bash"',
          ),
        ),
      );
    });

    test('a hosts value that is not a map is a FormatException', () {
      expect(
        () => _parse('hosts: 5\ntests: []\nbuilds: []\n'),
        throwsA(
          isA<FormatException>().having(
            (FormatException e) => e.message,
            'message',
            'hosts must be a map',
          ),
        ),
      );
    });

    test('a builds value that is not a list is a FormatException', () {
      expect(
        () => _parse('hosts: {}\ntests: []\nbuilds: {}\n'),
        throwsA(
          isA<FormatException>().having(
            (FormatException e) => e.message,
            'message',
            'builds must be a list',
          ),
        ),
      );
    });

    test('a build without name is rejected before its run is read', () {
      expect(
        () => _parse('hosts: {}\ntests: []\nbuilds:\n  - {run: just x}\n'),
        throwsA(
          isA<FormatException>().having(
            (FormatException e) => e.message,
            'message',
            'platforms.builds.name is required',
          ),
        ),
      );
    });

    test(
      'the first undeclared tests entry is the one reported, in list order',
      () {
        expect(
          () => _parse(
            'hosts: {mac: {ssh: mac, shell: zsh, dir: d}}\n'
            'tests: [mac, ghost, zzz]\nbuilds: []\n',
          ),
          throwsA(
            isA<FormatException>().having(
              (FormatException e) => e.message,
              'message',
              'platforms.tests names undeclared host "ghost"',
            ),
          ),
        );
      },
    );

    test(
      'a route walk with no host runs locally under the name route-walk',
      () {
        final PlatformsConfig c = _parse(
          'hosts: {}\ntests: []\nbuilds: []\n'
          'route_walk: {run: just route-walk}\n',
        );

        expect(c.routeWalks, hasLength(1));
        expect(c.routeWalks.single.name, 'route-walk');
        expect(c.routeWalks.single.run, 'just route-walk');
        expect(c.routeWalks.single.host, isNull);
      },
    );

    test('two local route walks are a FormatException naming local', () {
      expect(
        () => _parse(
          'hosts: {}\ntests: []\nbuilds: []\n'
          'route_walk:\n  - {run: just a}\n  - {run: just b}\n',
        ),
        throwsA(
          isA<FormatException>().having(
            (FormatException e) => e.message,
            'message',
            'platforms.route_walk runs twice on local',
          ),
        ),
      );
    });

    test('a route_walk given as a bare scalar is rejected as not a map', () {
      expect(
        () => _parse(
          'hosts: {}\ntests: []\nbuilds: []\nroute_walk: just route-walk\n',
        ),
        throwsA(
          isA<FormatException>().having(
            (FormatException e) => e.message,
            'message',
            'platforms.route_walk must be a map',
          ),
        ),
      );
    });
  });

  group('remoteInvocation', () {
    test('zsh runs the command in a login shell from the remote home dir', () {
      expect(
        remoteInvocation(_mac, 'just test'),
        "zsh -lic 'cd ~/Projects/smriti-mono/frontend && just test'",
      );
    });

    test('pwsh sets the location, then runs the encoded command through mise '
        'and pwsh 7', () {
      const String prefix =
          'Set-Location ~/Projects/smriti-mono/frontend; mise exec -- pwsh '
          '-NoProfile -EncodedCommand ';
      final String invocation = remoteInvocation(_win, 'just test');

      expect(invocation, startsWith(prefix));
      expect(_decodePwsh(invocation.substring(prefix.length)), 'just test');
    });

    test('pwsh carries quotes, variables, && and backticks in the command '
        'exactly', () {
      final String invocation = remoteInvocation(_win, _tricky);
      final String encoded = invocation.split('-EncodedCommand ').last;

      expect(_decodePwsh(encoded), _tricky);
    });

    test('zsh carries quotes, variables, single quotes and backticks in the '
        'command exactly', () {
      const String prefix = 'zsh -lic ';
      final String invocation = remoteInvocation(_mac, _tricky);

      expect(invocation, startsWith(prefix));
      expect(
        _unquoteZsh(invocation.substring(prefix.length)),
        'cd ~/Projects/smriti-mono/frontend && $_tricky',
      );
    });

    test('zsh escapes every single quote in the command as the POSIX '
        'close-escape-reopen sequence', () {
      final String invocation = remoteInvocation(_mac, "echo 'a' 'b'");

      expect(
        invocation,
        r"zsh -lic 'cd ~/Projects/smriti-mono/frontend && echo '\''a'\'' '\''b'\'''",
      );
    });
  });
}
