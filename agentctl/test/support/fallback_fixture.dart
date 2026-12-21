const String kFallbackEventsLib = 'packages/demo/lib/events.dart';
const String kFallbackEventsSource = 'class AnalyticsEvent {}\n';
const String kFallbackConfig = 'packages/demo/test/flutter_test_config.dart';
const String kFallbackConfigSource = '''
import '../lib/events.dart';

void registerFallbackValue<T>(T value) {}

void configure() => registerFallbackValue(AnalyticsEvent());
''';

String fallbackTestSource(String body) =>
    '''
import '../lib/events.dart';

T any<T>() => throw UnimplementedError();
T captureAny<T>() => throw UnimplementedError();
void verifyNever(void Function() call, {String? reason}) {}

class Bus {
  void add(AnalyticsEvent event) {}
  void setLabel(String label) {}
  void maybe(AnalyticsEvent? event) {}
  void find({required AnalyticsEvent event}) {}
}

void main() {
  final Bus bus = Bus();
  $body
}
''';
