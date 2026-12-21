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
    const Failure failure = Failure.timeout('git push', Duration(seconds: 90));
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
    // lint-allow: smriti/vacuous-asserts — checks == on two separately built equal values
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

  test("a gate failure's message is its text unchanged (A1)", () {
    expect(
      const Failure.gate('gh pr list --head x failed: HTTP 502').message,
      'gh pr list --head x failed: HTTP 502',
    );
  });

  test('a gate failure is transient only when flagged (A1)', () {
    expect(const Failure.gate('x').transient, isFalse);
    expect(const Failure.gate('x', isTransient: true).transient, isTrue);
  });

  test("an infra failure's message reads '<what>: still failing after "
      "retries: <last>' (A2)", () {
    expect(
      const Failure.infra('gh pr list', 'HTTP 502').message,
      'gh pr list: still failing after retries: HTTP 502',
    );
  });

  test('an infra failure is not transient (A2)', () {
    expect(const Failure.infra('gh pr list', 'HTTP 502').transient, isFalse);
  });
}
