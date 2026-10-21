import 'package:agentctl/src/workspace/data/repositories/config_repository.dart';
import 'package:agentctl/src/workspace/domain/file_store.dart';
import 'package:agentctl/src/workspace/domain/repositories/config_files.dart';
import 'package:agentctl/src/workspace/domain/repositories/config_repository_interface.dart';
import 'package:injectable/injectable.dart';

@LazySingleton(as: ConfigFiles)
class IoConfigFiles implements ConfigFiles {
  IoConfigFiles(this.files);

  final FileStore files;

  @override
  ConfigRepositoryInterface at(String path) =>
      ConfigRepository(path, files: files);
}
