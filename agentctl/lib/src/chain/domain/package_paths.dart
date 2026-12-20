import 'package:agentctl/src/workspace/domain/host_profile.dart';

bool inAnyPackage(String path, {bool selfHosting = false}) =>
    path == 'pubspec.lock' ||
    HostProfile.current.inPackages(path, selfHosting: selfHosting);
