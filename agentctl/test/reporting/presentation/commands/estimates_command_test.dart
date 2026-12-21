import 'dart:convert';

import 'package:agentctl/src/chain/domain/entities/agentctl_config.dart';
import 'package:agentctl/src/core/failure.dart';
import 'package:agentctl/src/github/domain/entities/board_config.dart';
import 'package:agentctl/src/reporting/presentation/commands/estimates_command.dart';
import 'package:agentctl/src/workspace/domain/repositories/config_repository_interface.dart';
import 'package:fpdart/fpdart.dart';
import 'package:get_it/get_it.dart';
import 'package:mocktail/mocktail.dart';
import 'package:test/test.dart';

import '../../../support/command_harness.dart';
import '../../../support/mocks.dart';

void main() {
  late CommandHarness harness;
  late MockConfigRepositoryInterface config;

  setUp(() {
    harness = CommandHarness();
    config = MockConfigRepositoryInterface();
    GetIt.instance.registerSingleton<ConfigRepositoryInterface>(config);
  });
  tearDown(GetIt.instance.reset);

  Map<String, Object?> result() =>
      jsonDecode(harness.out.toString().trim()) as Map<String, Object?>;

  test(
    'estimates without a board config plans with 10 steps a day (A18)',
    () async {
      when(() => config.board())
          .thenReturn(const Right<Failure, AgentctlConfig?>(null));

      expect(await harness.dispatch(EstimatesCommand(), <String>[]), 0);

      expect(result()['ok'], isTrue);
      expect(result()['summary'], 'no finished features yet — keep 10');
    },
  );

  test(
    'estimates with a board config plans with its steps_per_day (A18)',
    () async {
      when(() => config.board()).thenReturn(
        const Right<Failure, AgentctlConfig?>(
          AgentctlConfig(
            board: BoardConfig(
              owner: 'o',
              number: 1,
              fields: <String, String>{},
              statuses: <BoardStatus, String>{},
            ),
            stepsPerDay: 12,
          ),
        ),
      );

      expect(await harness.dispatch(EstimatesCommand(), <String>[]), 0);

      expect(result()['ok'], isTrue);
      expect(result()['summary'], 'no finished features yet — keep 12');
    },
  );
}
