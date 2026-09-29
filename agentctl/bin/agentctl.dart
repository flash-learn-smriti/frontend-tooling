import 'dart:io';

import 'package:agentctl/agentctl.dart';

Future<void> main(List<String> args) async {
  exitCode = await run(args);
}
