import 'package:agentctl/src/core/failure.dart';
import 'package:test/test.dart';

void main() {
  test("a process failure's message names the command, exit code and stderr "
      '(A5)', () {
    expect(
      const Failure.process('git push', 128, 'denied').message,
      "'git push' exited 128: denied",
    );
  });

  test("a file-system failure's message names the path and reason (A5)", () {
    expect(
      const Failure.fileSystem('lib/a.dart', 'not found').message,
      'lib/a.dart: not found',
    );
  });

  test("a parse failure's message names the source and reason (A5)", () {
    expect(
      const Failure.parse('plan.md', 'bad yaml').message,
      'plan.md: bad yaml',
    );
  });

  test("a timeout failure's message names the command and seconds waited, "
      'and it is transient (A5)', () {
    const failure = Failure.timeout('git push', Duration(seconds: 90));
    expect(failure.message, "'git push' timed out after 90s");
    expect(failure.transient, isTrue);
  });

  test('process, file-system and parse failures are not transient (A5)', () {
    expect(const Failure.process('git push', 128, 'denied').transient, isFalse);
    expect(const Failure.fileSystem('a', 'b').transient, isFalse);
    expect(const Failure.parse('a', 'b').transient, isFalse);
  });

  test('failures with equal fields are equal and differ when one field '
      'differs (A5)', () {
    expect(
      const Failure.process('git push', 128, 'denied'),
      const Failure.process('git push', 128, 'denied'),
    );
    expect(
      const Failure.process('git push', 128, 'denied'),
      isNot(const Failure.process('git push', 1, 'denied')),
    );
    expect(
      const Failure.timeout('x', Duration(seconds: 1)),
      isNot(const Failure.timeout('x', Duration(seconds: 2))),
    );
  });
}
