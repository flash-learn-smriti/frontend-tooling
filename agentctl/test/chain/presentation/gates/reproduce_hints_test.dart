import 'package:agentctl/src/chain/presentation/gates/reproduce_hints.dart';
import 'package:agentctl/src/gates/domain/gates.dart';
import 'package:agentctl/src/workspace/domain/platforms.dart';
import 'package:test/test.dart';

const PlatformHost mac = PlatformHost(
  name: 'mac',
  ssh: 'mac',
  shell: RemoteShell.zsh,
  dir: 'proj',
);

PlatformsConfig config({
  String testCommand = 'just test',
  List<PlatformCommand> builds = const <PlatformCommand>[],
  List<PlatformCommand> walks = const <PlatformCommand>[],
}) => PlatformsConfig(
  hosts: <String, PlatformHost>{'mac': mac},
  tests: <String>['mac'],
  testCommand: testCommand,
  builds: builds,
  routeWalks: walks,
);

GateOutcome failing(Map<String, Object?> checks) =>
    GateOutcome(1, <String, Object?>{'checks': checks}, '');

const String header =
    'These checks ran on another machine. Reproduce one there before you '
    'fix it: the fixer runs on Linux and may ssh to the host.\n';

void main() {
  test('no platforms config gives no section, whatever failed', () {
    expect(
      reproduceOnHosts(<GateOutcome>[
        failing(<String, Object?>{'test:mac': false}),
      ], null),
      '',
    );
  });

  test('no failures, or only passing checks, give no section', () {
    expect(reproduceOnHosts(<GateOutcome>[], config()), '');
    expect(
      reproduceOnHosts(<GateOutcome>[
        failing(<String, Object?>{
          'test:mac': true,
          'test:other': null,
          'route-walk:mac': 'no',
        }),
        GateOutcome(0, <String, Object?>{}, ''),
      ], config()),
      '',
    );
  });

  test(
    'a red test on a known host gives the header and the exact ssh rerun',
    () {
      final String text = reproduceOnHosts(<GateOutcome>[
        failing(<String, Object?>{'test:mac': false}),
      ], config());

      expect(
        text,
        '$header'
        r"- `test:mac` is red on mac (runs `just test`). Rerun it there: `ssh mac 'zsh -lic '\''cd ~/proj && just test'\'''`",
      );
    },
  );

  test('a check with no host, an unknown host, an empty test command or an unknown kind gives no line', () {
    expect(
      reproduceOnHosts(<GateOutcome>[
        failing(<String, Object?>{
          'test:win': false,
          'build:web': false,
          'lint:mac': false,
          'mac': false,
        }),
      ], config()),
      '',
    );
    expect(
      reproduceOnHosts(<GateOutcome>[
        failing(<String, Object?>{'test:mac': false}),
      ], config(testCommand: '')),
      '',
    );
  });

  test('a red route walk gives the line that reruns it on its host', () {
    final String text = reproduceOnHosts(
      <GateOutcome>[
        failing(<String, Object?>{'route-walk:mac': false}),
      ],
      config(
        walks: const <PlatformCommand>[
          PlatformCommand(name: 'walk', run: 'just route-walk', host: mac),
        ],
      ),
    );

    expect(
      text,
      '$header'
      r"- `route-walk:mac` is red on mac (runs `just route-walk`). Rerun it there: `ssh mac 'zsh -lic '\''cd ~/proj && just route-walk'\'''`",
    );
  });

  test('a named remote web route walk gives its own ssh rerun', () {
    final String text = reproduceOnHosts(
      <GateOutcome>[
        failing(<String, Object?>{'route-walk:web': false}),
      ],
      config(
        walks: const <PlatformCommand>[
          PlatformCommand(name: 'web', run: 'just route-walk-web', host: mac),
        ],
      ),
    );

    expect(text, contains('`route-walk:web` is red on mac'));
    expect(text, contains('just route-walk-web'));
    expect(text, contains('ssh mac'));
  });

  test('a red build with a host gives its line, and a build without a host gives none', () {
    final PlatformsConfig cfg = config(
      builds: const <PlatformCommand>[
        PlatformCommand(name: 'windows', run: 'just build-gate mac', host: mac),
        PlatformCommand(name: 'web', run: 'just build-gate web'),
      ],
    );

    expect(
      reproduceOnHosts(<GateOutcome>[
        failing(<String, Object?>{'build:windows': false}),
      ], cfg),
      '$header'
      r"- `build:windows` is red on mac (runs `just build-gate mac`). Rerun it there: `ssh mac 'zsh -lic '\''cd ~/proj && just build-gate mac'\'''`",
    );
    expect(
      reproduceOnHosts(<GateOutcome>[
        failing(<String, Object?>{'build:web': false}),
      ], cfg),
      '',
    );
  });

  test(
    'a check red in several failures gives one line each, in first-seen order',
    () {
      final String text = reproduceOnHosts(
        <GateOutcome>[
          failing(<String, Object?>{'test:mac': false, 'build:windows': false}),
          failing(<String, Object?>{'test:mac': false}),
        ],
        config(
          builds: const <PlatformCommand>[
            PlatformCommand(
              name: 'windows',
              run: 'just build-gate mac',
              host: mac,
            ),
          ],
        ),
      );

      expect(
        text,
        '$header'
        r"- `test:mac` is red on mac (runs `just test`). Rerun it there: `ssh mac 'zsh -lic '\''cd ~/proj && just test'\'''`"
        '\n'
        r"- `build:windows` is red on mac (runs `just build-gate mac`). Rerun it there: `ssh mac 'zsh -lic '\''cd ~/proj && just build-gate mac'\'''`",
      );
    },
  );
}
