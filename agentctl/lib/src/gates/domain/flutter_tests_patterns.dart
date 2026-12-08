part of 'flutter_tests.dart';

final RegExp _noMatchingCallsWithCalls = RegExp(
  r'No matching calls[\s\S]*(\[VERIFIED\]|called\(0\))',
);

final RegExp _identicalExpectedActual = RegExp(
  r'^\s*Expected: <([\s\S]*?)>\n\s*Actual: <\1>',
  multiLine: true,
);

const String _packagePrefix = r'(?:(?:packages|apps|tool)/[^/\s]+/)?';

final RegExp _analyzerInTestFile = RegExp(
  '• ${_packagePrefix}test/\\S*\\.dart:\\d+:\\d+ •',
);

final RegExp _analyzerDiagnostic = RegExp(r'• (\S+?):\d+:\d+ •');

final RegExp _underTestDir = RegExp('^${_packagePrefix}test/');

final RegExp _teardownTimeout = RegExp(
  r'TimeoutException[\s\S]*\n(?:[^\n]*runTearDowns|[ \t]*' +
      _packagePrefix +
      r'test/[^\n]*\.tearDown\b)',
);

final RegExp _registerFallbackValue = RegExp(
  'registerFallbackValue|Bad state: A test tried to use',
);
final RegExp _getItNotRegistered = RegExp('is not registered inside GetIt');
final RegExp _getItAlreadyRegistered = RegExp(
  'is already registered inside GetIt',
);
final RegExp _verificationInProgress = RegExp(
  'There is already a verification in progress',
);
final RegExp _semanticsHandleActive = RegExp(
  'A SemanticsHandle was active at the end of the test',
);
final RegExp _foundationDebugVariable = RegExp(
  'The value of a foundation debug variable was changed by the test',
);
final RegExp _streamAlreadyListened = RegExp(
  'Stream has already been listened to',
);
const String _pumpAndSettleTimedOut = 'pumpAndSettle timed out';

final List<RegExp> testSidePatterns = <RegExp>[
  _registerFallbackValue,
  _getItNotRegistered,
  _getItAlreadyRegistered,
  _noMatchingCallsWithCalls,
  _verificationInProgress,
  _identicalExpectedActual,
  _semanticsHandleActive,
  _foundationDebugVariable,
  _streamAlreadyListened,
  RegExp(_pumpAndSettleTimedOut),
  _teardownTimeout,
  _analyzerInTestFile,
];

final List<({RegExp pattern, String hint})>
harnessErrorPatterns = <({String hint, RegExp pattern})>[
  (
    pattern: _registerFallbackValue,
    hint:
        "register the fallback in the package's test/flutter_test_config.dart",
  ),
  (
    pattern: RegExp(
      "MissingStubError|No stub was found|type 'Null' is not a subtype",
    ),
    hint: 'stub the mocked call',
  ),
  (pattern: _getItNotRegistered, hint: 'register it in setUp'),
  (
    pattern: _getItAlreadyRegistered,
    hint: 'reset GetIt in tearDown so each test registers once',
  ),
  (
    pattern: _noMatchingCallsWithCalls,
    hint: 'the stub expects a call that the code under test did not make',
  ),
  (
    pattern: _verificationInProgress,
    hint: 'finish the mock verification before starting another',
  ),
  (
    pattern: _identicalExpectedActual,
    hint: 'give the value a toString or equality that tells instances apart',
  ),
  (
    pattern: _semanticsHandleActive,
    hint: 'dispose the SemanticsHandle before the test ends',
  ),
  (
    pattern: _foundationDebugVariable,
    hint: 'restore the foundation debug variable in tearDown',
  ),
  (
    pattern: _streamAlreadyListened,
    hint: 'listen to the stream once, or make it a broadcast stream',
  ),
  (
    pattern: _analyzerInTestFile,
    hint: "fix the analyzer error in the test's own file",
  ),
  (
    pattern: RegExp('No (Material)?Localizations( widget)? found'),
    hint: 'add the localization delegates',
  ),
  (
    pattern: RegExp(
      'No Material widget found|No Directionality widget|No MediaQuery',
    ),
    hint: 'wrap it in the app harness',
  ),
  (
    pattern: RegExp(
      r'ThemeExtension.*\bnull\b|Null check operator used on a null value',
      dotAll: true,
    ),
    hint: 'add the theme extensions the widget reads',
  ),
  (
    pattern: RegExp(
      r'ProviderNotFoundException|BlocProvider\.of\(\) called with a context',
    ),
    hint: 'provide the bloc',
  ),
  (
    pattern: RegExp('$_pumpAndSettleTimedOut|Test timed out|TimeoutException'),
    hint: 'a timer or animation is still pending; pump a fixed duration',
  ),
  (
    pattern: RegExp('A Timer is still pending'),
    hint: 'cancel the timer or pump past it before the test ends',
  ),
  (
    pattern: RegExp('LateInitializationError'),
    hint: 'initialise the late field in setUp',
  ),
];
