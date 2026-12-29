import 'package:agentctl/src/gates/data/remote_checkout.dart';
import 'package:agentctl/src/gates/presentation/platform_gates.dart';
import 'package:agentctl/src/workspace/domain/platforms.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';

RemoteRunner sshRemoteRunner(Workspace ws) =>
    (PlatformHost host, String command, {Duration? timeout}) =>
        RemoteCheckout(ws, host).run(command, timeout: timeout);

LocalRunner zshLocalRunner(Workspace ws) =>
    (String command, {Duration? timeout}) => ws.runWithEnv(
      'zsh',
      <String>['-c', command],
      env: const <String, String>{},
      timeout: timeout,
    );
