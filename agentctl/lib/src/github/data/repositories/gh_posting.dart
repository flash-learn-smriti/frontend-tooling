import 'dart:convert';
import 'dart:math';

typedef GhRun = Future<String> Function(List<String> args, {String? input});

final Random _random = Random.secure();

String newMarker() {
  final String nonce = <String>[
    for (int i = 0; i < 6; i++)
      _random.nextInt(256).toRadixString(16).padLeft(2, '0'),
  ].join();
  return '<!-- agentctl:$nonce -->';
}

Future<List<String>> listBodies(String path, GhRun run) async => <String>[
  for (final String line in const LineSplitter().convert(
    await run(<String>['api', path, '--paginate', '--jq', '.[].body | @json']),
  ))
    if (line.trim().isNotEmpty) jsonDecode(line) as String,
];
