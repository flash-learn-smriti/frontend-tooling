import 'dart:io';

import 'package:agentctl/src/workspace/domain/host_environment.dart';
import 'package:injectable/injectable.dart';

@LazySingleton(as: HostEnvironment)
class IoHostEnvironment implements HostEnvironment {
  const IoHostEnvironment();

  @override
  String? operator [](String key) => Platform.environment[key];

  @override
  Map<String, String> get all => Platform.environment;
}

class MapHostEnvironment implements HostEnvironment {
  const MapHostEnvironment(this._vars);

  final Map<String, String> _vars;

  @override
  String? operator [](String key) => _vars[key];

  @override
  Map<String, String> get all => _vars;
}
