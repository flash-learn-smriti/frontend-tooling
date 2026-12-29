import 'package:agentctl/src/core/layout/uncommented_lines.dart';
import 'package:test/test.dart';

void main() {
  test('a block comment over several lines keeps the line count', () {
    expect(uncommentedLines('a\n/* b\n c */\nd // e\nf'), <String>[
      'a',
      '',
      '',
      'd ',
      'f',
    ]);
  });

  test('a line comment is dropped and the code before it is kept', () {
    expect(uncommentedLines('x = 1; // note'), <String>['x = 1; ']);
  });
}
