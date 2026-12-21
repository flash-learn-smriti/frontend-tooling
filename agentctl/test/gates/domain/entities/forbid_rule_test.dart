import 'package:agentctl/src/core/failure.dart';
import 'package:agentctl/src/gates/domain/entities/forbid_rule.dart';
import 'package:fpdart/fpdart.dart';
import 'package:test/test.dart';
import 'package:yaml/yaml.dart';

const String _kP = 'tool/agentctl/config.yaml';

Object? _node(String yaml) => (loadYaml(yaml) as YamlMap?)?['forbid_global'];

Either<Failure, List<ForbidRule>> _parse(String yaml) =>
    parseForbidGlobal(_node(yaml));

Either<Failure, List<ForbidRule>> _fail(String reason) =>
    Left<Failure, List<ForbidRule>>(Failure.parse(_kP, reason));

void main() {
  test('parseForbidGlobal of null is empty and of a list of pattern/why maps '
      'is the rules in order (A11)', () {
    final Either<Failure, List<ForbidRule>> empty = parseForbidGlobal(null);
    expect(empty.isRight(), isTrue);
    expect(empty.getRight().toNullable(), isEmpty);
    final Either<Failure, List<ForbidRule>> rules = _parse(
      'forbid_global:\n'
      '  - {pattern: "any\\\\(", why: "no mocktail any"}\n'
      '  - {pattern: "print\\\\(", why: "no print"}\n',
    );
    expect(rules.isRight(), isTrue);
    expect(
      rules.getRight().toNullable(),
      equals(const <ForbidRule>[
        ForbidRule(r'any\(', 'no mocktail any'),
        ForbidRule(r'print\(', 'no print'),
      ]),
    );
  });

  test('parseForbidGlobal returns an unmodifiable list', () {
    final Either<Failure, List<ForbidRule>> rules = _parse(
      'forbid_global:\n  - {pattern: "a", why: "b"}\n',
    );
    expect(
      () => rules.getRight().toNullable()!.add(const ForbidRule('c', 'd')),
      throwsUnsupportedError,
    );
  });

  test("a node that is not a list fails with 'tool/agentctl/config.yaml: "
      "forbid_global is not a list' (A11)", () {
    final Either<Failure, List<ForbidRule>> result = _parse('forbid_global: x');
    expect(result, _fail('forbid_global is not a list'));
    expect(
      result.getLeft().toNullable()!.message,
      'tool/agentctl/config.yaml: forbid_global is not a list',
    );
  });

  test('an entry missing or blank in pattern or why fails naming the index '
      'and key word for word (A11)', () {
    expect(
      _parse('forbid_global: [x]'),
      _fail('forbid_global[0] needs a non-empty pattern'),
    );
    expect(
      _parse('forbid_global: [{pattern: a}]'),
      _fail('forbid_global[0] needs a non-empty why'),
    );
    expect(
      _parse('forbid_global: [{why: a}]'),
      _fail('forbid_global[0] needs a non-empty pattern'),
    );
    expect(
      _parse('forbid_global: [{pattern: a, why: b}, {pattern: "  ", why: b}]'),
      _fail('forbid_global[1] needs a non-empty pattern'),
    );
    expect(
      _parse('forbid_global: [{pattern: a, why: ""}]'),
      _fail('forbid_global[0] needs a non-empty why'),
    );
  });

  test('a pattern that does not compile fails with the RegExp message word '
      'for word (A11)', () {
    final String bad = <String>['(', 'unclosed'].join();
    final String message = () {
      try {
        RegExp(bad);
      } on FormatException catch (e) {
        return e.message;
      }
      throw StateError('pattern compiled');
    }();
    expect(
      _parse('forbid_global: [{pattern: "$bad", why: a}]'),
      _fail('forbid_global[0] pattern does not compile: $message'),
    );
  });
}
