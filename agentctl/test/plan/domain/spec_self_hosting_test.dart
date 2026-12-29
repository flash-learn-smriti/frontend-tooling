import 'package:agentctl/src/plan/domain/spec.dart';
import 'package:agentctl/src/workspace/data/io/system_clock.dart';
import 'package:agentctl/src/workspace/data/repositories/git_repository.dart';
import 'package:agentctl/src/workspace/domain/retry.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:test/test.dart';

import '../../_fixture.dart';

const String _kReq = 'docs/specs/topic/requirements.md';

String _doc(String front, {String body = '# Topic\n'}) =>
    '---\n$front\n---\n$body';

void main() {
  late Fixture f;

  setUp(() async => f = await Fixture.create());
  tearDown(() => f.dispose());

  Future<void> commitRequirements(String content) async {
    f.write(_kReq, content);
    await f.git(<String>['commit', '-q', '-am', 'requirements']);
  }

  test('selfHosting is true when the requirements frontmatter says '
      'self_hosting: true (A3)', () {
    f.write(_kReq, _doc('status: Draft\nself_hosting: true'));
    expect(Plan.load(f.ws, 'topic').selfHosting, isTrue);
  });

  test('selfHosting is false when the key is absent (A3, A28)', () {
    expect(Plan.load(f.ws, 'topic').selfHosting, isFalse);
    f.write(_kReq, _doc('status: Draft\nself_hosting: false'));
    expect(Plan.load(f.ws, 'topic').selfHosting, isFalse);
  });

  test('frontmatterFlag reads only true and false: quotes, comments and '
      'other words are null', () {
    expect(frontmatterFlag(_doc('self_hosting: true'), 'self_hosting'), true);
    expect(frontmatterFlag(_doc('self_hosting: false'), 'self_hosting'), false);
    expect(
      frontmatterFlag('---\r\nself_hosting: true  \r\n---\r\n', 'self_hosting'),
      true,
    );
    for (final String bad in <String>[
      'self_hosting: "true"',
      "self_hosting: 'true'",
      'self_hosting: true # yes',
      'self_hosting: yes',
      'self_hosting: True',
      'self_hosting:',
      '# self_hosting: true',
      ' self_hosting: true',
    ]) {
      expect(frontmatterFlag(_doc(bad), 'self_hosting'), isNull, reason: bad);
    }
    expect(frontmatterFlag('no frontmatter', 'self_hosting'), isNull);
  });

  test('a self_hosting line in the body, not the frontmatter, is ignored', () {
    final String doc = _doc('status: Draft', body: '# T\nself_hosting: true\n');
    expect(frontmatterFlag(doc, 'self_hosting'), isNull);
    f.write(_kReq, doc);
    expect(Plan.load(f.ws, 'topic').selfHosting, isFalse);
  });

  test('selfHostingAtHead reads the committed requirements, not an '
      'uncommitted edit (A7)', () async {
    await commitRequirements(_doc('self_hosting: true'));
    f.write(_kReq, _doc('self_hosting: false'));
    expect(await selfHostingAtHead(_git(f.ws), 'topic'), isTrue);

    await commitRequirements(_doc('status: Draft'));
    f.write(_kReq, _doc('self_hosting: true'));
    expect(await selfHostingAtHead(_git(f.ws), 'topic'), isFalse);
    expect(await selfHostingAtHead(_git(f.ws), 'missing'), isFalse);
  });
}

GitRepository _git(Workspace ws) =>
    GitRepository(ws, InfraRetry(clock: const SystemClock()));
