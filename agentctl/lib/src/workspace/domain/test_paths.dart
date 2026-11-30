/// The directories of a package that hold test code.
const testDirs = ['test', 'integration_test'];

/// Whether [path] is a `*_test.dart` under an `integration_test/` segment.
bool isIntegrationTest(String path) =>
    path.endsWith('_test.dart') &&
    (path.startsWith('integration_test/') ||
        path.contains('/integration_test/'));

/// Whether [command] is a `flutter test` run on the Linux device.
bool isDeviceCommand(String command) =>
    flutterTestRun(command)?.device == 'linux';

/// The `flutter test` options that take a value.
const testValueOptions = {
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

/// A `flutter test` command's device and the `.dart` files it names.
typedef FlutterTestRun = ({String? device, List<String> files});

/// The device and named `.dart` files of [command]'s `flutter test` run, or
/// null when it is not one.
FlutterTestRun? flutterTestRun(String command) {
  final args = RegExp(r'\bflutter\s+test\b(.*)').firstMatch(command)?[1];
  if (args == null) return null;
  final words = args.split(RegExp(r'[\s;&|]+')).where((w) => w.isNotEmpty);
  String? device;
  final files = <String>[];
  String? previous;
  for (final w in words) {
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
