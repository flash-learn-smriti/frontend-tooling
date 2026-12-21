import 'package:agentctl/src/workspace/domain/repositories/config_repository_interface.dart';

abstract interface class ConfigFiles {
  ConfigRepositoryInterface at(String path);
}
