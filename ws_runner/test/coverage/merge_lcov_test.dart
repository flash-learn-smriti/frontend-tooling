import 'package:test/test.dart';
import 'package:ws_runner/ws_runner.dart';

void main() {
  group('mergeLcov', () {
    test('an empty map merges to an empty report', () {
      expect(mergeLcov('/repo', const <String, String>{}), '');
    });

    test('emits the packages in key order, whatever the insertion order', () {
      expect(
        mergeLcov('/repo', <String, String>{
          'packages/b': 'SF:lib/b.dart\nDA:1,1\nend_of_record\n',
          'packages/a': 'SF:lib/a.dart\nend_of_record\n',
        }),
        'SF:packages/a/lib/a.dart\nend_of_record\n'
        'SF:packages/b/lib/b.dart\nDA:1,1\nend_of_record\n',
      );
    });

    test('joins a relative SF path onto its package and normalizes it', () {
      expect(
        mergeLcov('/repo', <String, String>{
          'packages/a': 'SF:../b/lib/x.dart\nSF:./lib/./y.dart\n',
        }),
        'SF:packages/b/lib/x.dart\nSF:packages/a/lib/y.dart\n',
      );
    });

    test('makes an absolute SF path inside the root relative to it', () {
      expect(
        mergeLcov('/repo', <String, String>{
          'packages/a': 'SF:/repo/packages/a/lib/a.dart\n',
        }),
        'SF:packages/a/lib/a.dart\n',
      );
    });

    test('keeps an absolute SF path outside the root unchanged', () {
      expect(
        mergeLcov('/repo', <String, String>{
          'packages/a': 'SF:/elsewhere/x.dart\n',
        }),
        'SF:/elsewhere/x.dart\n',
      );
    });

    test('keeps an absolute SF path equal to the root unchanged', () {
      expect(
        mergeLcov('/repo', <String, String>{'packages/a': 'SF:/repo\n'}),
        'SF:/repo\n',
      );
    });

    test('drops empty lines and passes other records through as written', () {
      expect(
        mergeLcov('/repo', <String, String>{
          'packages/a':
              'TN:\nSF:lib/a.dart\nFN:1,main\n\nDA:1,0\nend_of_record\n',
        }),
        'TN:\nSF:packages/a/lib/a.dart\nFN:1,main\nDA:1,0\nend_of_record\n',
      );
    });

    test('ends the last line with a newline even when the input does not', () {
      expect(
        mergeLcov('/repo', <String, String>{
          'packages/a': 'SF:lib/a.dart\nend_of_record',
        }),
        'SF:packages/a/lib/a.dart\nend_of_record\n',
      );
    });
  });
}
