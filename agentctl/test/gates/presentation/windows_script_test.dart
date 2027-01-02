import 'package:agentctl/src/gates/presentation/polish_gate.dart';
import 'package:test/test.dart';

// lint-allow: smriti/test-mirror — one helper of polish_gate.dart
void main() {
  test('windowsScript swaps .sh for .ps1 and leaves other names', () {
    expect(
      windowsScript('tool/check_import_boundaries.sh'),
      'tool/check_import_boundaries.ps1',
    );
    expect(windowsScript('tool/check.ps1'), 'tool/check.ps1');
  });
}
