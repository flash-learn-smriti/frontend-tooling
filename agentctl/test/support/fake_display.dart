import 'package:agentctl/src/workspace/domain/virtual_display.dart';

const Map<String, String> kFakeDisplayEnv = <String, String>{
  'DISPLAY': ':99',
  'GDK_BACKEND': 'x11',
  'NO_AT_BRIDGE': '1',
};

class FakeDisplay implements VirtualDisplay {
  FakeDisplay({this.log, this.failure});

  final List<String>? log;
  final DisplayUnavailable? failure;

  @override
  Future<Map<String, String>> start() async {
    log?.add('start');
    if (failure != null) {
      throw failure!;
    }
    return kFakeDisplayEnv;
  }

  @override
  Future<void> stop() async => log?.add('stop');
}
