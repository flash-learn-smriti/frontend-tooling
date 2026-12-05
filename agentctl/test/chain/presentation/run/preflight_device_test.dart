import 'package:agentctl/src/core/result.dart';
import 'package:fpdart/fpdart.dart';
import 'package:mocktail/mocktail.dart';
import 'package:test/test.dart';

import '../../../_fixture.dart';
import '../../../support/preflight_unit.dart';

void main() {
  late PreflightUnit p;

  const String cache = '.dart_tool/hooks_runner/shared/download-x/lib.so';
  const String integrationStep = 'packages/demo/integration_test/a_test.dart';

  Matcher gateError(Object message) =>
      isA<GateError>().having((GateError e) => e.message, 'message', message);

  void seedChain({required bool device}) {
    p.u.files.write('/w/packages/demo/linux/CMakeLists.txt', '');
    p.u.files.write(
      '/w/docs/specs/topic/chains/01-first/01-01-first.md',
      device
          ? stepFile2(
              fields: <String, String>{
                'tests':
                    '\n  - file: $integrationStep'
                    '\n    cases: ["a case"]',
                'verify':
                    '["cd packages/demo && flutter test -d linux '
                    'integration_test/a_test.dart", '
                    '"cd packages/demo && dart analyze"]',
              },
            )
          : stepFile(id: '01-01'),
    );
  }

  void mainCheckoutHoldsCache() {
    when(() => p.git.mainWorktree()).thenAnswer((_) async => right('/main'));
    when(() => p.git.commonDir()).thenAnswer((_) async => right('.git'));
    when(() => p.git.configValue(any())).thenAnswer((_) async => right(null));
    p.u.files
      ..createDir('/main/.dart_tool/hooks_runner/shared/download-x/')
      ..write('/main/$cache', 'lib');
  }

  void toolchain({required bool xvfb, required bool artifacts}) {
    if (xvfb) {
      p.u.files.write('/usr/bin/Xvfb', '');
    }
    if (artifacts) {
      p.u.files.createDir('/sdk/bin/cache/artifacts/engine/linux-x64/');
    }
  }

  setUp(() {
    p = PreflightUnit()..happy();
  });

  test('a chain with an integration step seeds native assets from the main checkout (A17)', () async {
    seedChain(device: true);
    mainCheckoutHoldsCache();
    toolchain(xvfb: true, artifacts: true);

    expect(await p.preflight.preflight(), isTrue);
    expect(p.u.files.exists(p.u.ws.abs(cache)), isTrue);
  });

  test(
    'a missing Xvfb stops preflight naming mise run setup:system (A17)',
    () async {
      seedChain(device: true);
      mainCheckoutHoldsCache();
      toolchain(xvfb: false, artifacts: true);

      await expectLater(
        p.preflight.preflight(),
        throwsA(
          gateError(
            'device toolchain: Xvfb is not installed: mise run setup:system',
          ),
        ),
      );
    },
  );

  test('missing linux-x64 engine artifacts stop preflight naming flutter precache --linux (A17)', () async {
    seedChain(device: true);
    mainCheckoutHoldsCache();
    toolchain(xvfb: true, artifacts: false);

    await expectLater(
      p.preflight.preflight(),
      throwsA(
        gateError(
          'device toolchain: linux-x64 engine artifacts are missing: '
          'flutter precache --linux',
        ),
      ),
    );
  });

  test(
    'a chain without device steps checks neither and seeds nothing (A17)',
    () async {
      seedChain(device: false);
      mainCheckoutHoldsCache();
      toolchain(xvfb: false, artifacts: false);

      expect(await p.preflight.preflight(), isTrue);
      expect(p.u.files.exists(p.u.ws.abs(cache)), isFalse);
      verifyNever(() => p.git.mainWorktree());
    },
  );
}
