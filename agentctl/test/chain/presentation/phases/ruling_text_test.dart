import 'package:agentctl/src/chain/presentation/phases/ruling_text.dart';
import 'package:test/test.dart';

const Map<String, Object?> _kRuling = <String, Object?>{
  'verdict': 'test_wrong',
  'authority': 'A3',
  'reasoning': 'r',
  'instructions': 'i',
};

void main() {
  test("an entry without an amendment gives today's ruling text exactly "
      '(A17)', () {
    expect(
      rulingText(const <String, Object?>{
        'dispute': <String, Object?>{},
        'ruling': _kRuling,
      }),
      '**test_wrong** (A3): r\n\ni',
    );
  });

  test('an entry with an amendment adds its sha8 and its summary (A17)', () {
    expect(
      rulingText(const <String, Object?>{
        'dispute': <String, Object?>{},
        'ruling': _kRuling,
        'amendment': <String, String>{
          'sha': 'abc12345deadbeef',
          'summary': 's',
        },
      }),
      '**test_wrong** (A3): r\n\ni\n\n**Amendment** (`abc12345`): s',
    );
  });

  test('missing ruling fields render empty (A17)', () {
    expect(
      rulingText(const <String, Object?>{
        'dispute': <String, Object?>{},
        'ruling': <dynamic, dynamic>{},
      }),
      '**** (): \n\n',
    );
  });
}
