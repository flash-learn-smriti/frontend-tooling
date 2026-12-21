import 'package:agentctl/src/chain/domain/entities/finding.dart';
import 'package:test/test.dart';

void main() {
  group('findings', () {
    test('keep the reviewer unit they came from', () {
      const Finding f = Finding(
        id: 'S1',
        data: <String, Object?>{'title': 't'},
        source: '01-01',
      );
      expect(Finding.fromJson(f.toJson()).source, '01-01');
    });

    test('from a state file without a source have none', () {
      final Map<String, Object?> j = const Finding(
        id: 'S1',
        data: <String, Object?>{'title': 't'},
        source: '01-01',
      ).toJson()..remove('source');
      expect(Finding.fromJson(j).source, '');
    });

    test('expose the rule the reviewer tagged them with', () {
      const Finding f = Finding(
        id: 'S1',
        data: <String, Object?>{'rule': 'smriti/clock'},
      );

      expect(f.rule, 'smriti/clock');
    });

    test('without a rule have an empty one', () {
      const Finding f = Finding(id: 'S1', data: <String, Object?>{});

      expect(f.rule, '');
    });

    test('keep the rule across a json round trip', () {
      const Finding f = Finding(
        id: 'S1',
        data: <String, Object?>{'rule': 'judgment'},
      );

      expect(Finding.fromJson(f.toJson()).rule, f.rule);
    });
  });
}
