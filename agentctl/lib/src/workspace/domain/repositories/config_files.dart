import 'config_repository_interface.dart';

abstract interface class ConfigFiles {
  /// The config.yaml at [path] (absolute).
  ConfigRepositoryInterface at(String path);
}
