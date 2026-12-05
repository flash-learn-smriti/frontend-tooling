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
  });
}
