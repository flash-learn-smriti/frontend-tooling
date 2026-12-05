const List<String> testDirs = <String>['test', 'integration_test'];

bool isIntegrationTest(String path) =>
    path.endsWith('_test.dart') &&
    (path.startsWith('integration_test/') ||
        path.contains('/integration_test/'));

bool isDeviceCommand(String command) =>
    flutterTestRun(command)?.device == 'linux';

const Set<String> testValueOptions = <String>{
  '-d',
  '--device-id',
  '-x',
  '--exclude-tags',
  '-t',
  '--tags',
  '-n',
  '--name',
  '--plain-name',
  '-r',
  '--reporter',
};

typedef FlutterTestRun = ({String? device, List<String> files});

FlutterTestRun? flutterTestRun(String command) {
  final String? args = RegExp(r'\bflutter\s+test\b(.*)')
      .firstMatch(command)?[1];
  if (args == null) {
    return null;
  }
  final Iterable<String> words = args
      .split(RegExp(r'[\s;&|]+'))
      .where((String w) => w.isNotEmpty);
  String? device;
  final List<String> files = <String>[];
  String? previous;
  for (final String w in words) {
    if (previous == '-d' || previous == '--device-id') {
      device = w;
    } else if (!w.startsWith('-') &&
        !testValueOptions.contains(previous) &&
        w.endsWith('.dart')) {
      files.add(w);
    }
    previous = w;
  }
  return (device: device, files: files);
}
