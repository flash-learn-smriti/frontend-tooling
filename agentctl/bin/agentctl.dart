import 'dart:io';

import 'package:agentctl/agentctl.dart';
import 'package:agentctl/src/core/di/injection.dart';
import 'package:get_it/get_it.dart';

Future<void> main(List<String> args) async {
  configureDependencies(GetIt.instance);
  exitCode = await run(args);
}
