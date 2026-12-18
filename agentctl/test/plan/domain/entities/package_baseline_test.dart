import 'package:agentctl/src/core/failure.dart';
import 'package:agentctl/src/plan/domain/entities/package_baseline.dart';
import 'package:fpdart/fpdart.dart';
import 'package:test/test.dart';

const String _kPure =
    'name: demo\nversion: 0.1.0\ndependencies:\n  collection: ^1.19.0\n'
    '  core:\ndev_dependencies:\n  test: ^1.0.0\n';

const String _kFlutter =
    'name: demo\nversion: 0.1.0\ndependencies:\n  flutter:\n    sdk: flutter\n'
    '  collection: ^1.19.0\n  core:\ndev_dependencies:\n  test: ^1.0.0\n';

Failure? _failure(Either<Failure, PackageBaseline> r) =>
    r.match((Failure f) => f, (_) => null);

void main() {
  test('reads the version, the dependency and dev_dependency names and '
      'their constraints (A3)', () {
    expect(
      PackageBaseline.fromPubspec(_kPure),
      const Right<Failure, PackageBaseline>(
        PackageBaseline(
          version: '0.1.0',
          deps: <String>{'collection', 'core'},
          devDeps: <String>{'test'},
          flutter: false,
          constraints: <String, String>{
            'collection': '^1.19.0',
            'test': '^1.0.0',
          },
        ),
      ),
    );
  });

  test('keeps a constraint as written and leaves sdk, path and bare '
      'workspace entries out (A3)', () {
    const String text =
        'name: demo\ndependencies:\n  fpdart: ^1.2.0\n'
        '  meta: ">=1.15.0 <2.0.0"\n  flutter:\n    sdk: flutter\n'
        '  design:\n  local:\n    path: ../local\n';
    expect(
      PackageBaseline.fromPubspec(text).toNullable()?.constraints,
      <String, String>{'fpdart': '^1.2.0', 'meta': '>=1.15.0 <2.0.0'},
    );
  });

  test('a pubspec without dependencies has no constraints (A3)', () {
    expect(
      PackageBaseline.fromPubspec('name: x\n').toNullable()?.constraints,
      isEmpty,
    );
  });

  test('a bare workspace dependency counts as a dependency (A11)', () {
    final PackageBaseline? baseline = PackageBaseline.fromPubspec(_kPure)
        .toNullable();
    expect(baseline?.deps, contains('core'));
  });

  test('flutter is true when an entry is sdk: flutter and false for pure '
      'Dart (A12)', () {
    expect(PackageBaseline.fromPubspec(_kFlutter).toNullable()?.flutter, true);
    expect(PackageBaseline.fromPubspec(_kPure).toNullable()?.flutter, false);
  });

  test('a pubspec without version: gives an empty version (A13)', () {
    expect(
      PackageBaseline.fromPubspec('name: x\n'),
      const Right<Failure, PackageBaseline>(
        PackageBaseline(
          version: '',
          deps: <String>{},
          devDeps: <String>{},
          flutter: false,
        ),
      ),
    );
  });

  test('unparsable YAML or a non-map document is a parse Failure '
      '(A16)', () {
    expect(
      _failure(PackageBaseline.fromPubspec('a: [\n'))?.message,
      startsWith('pubspec.yaml: '),
    );
    expect(
      _failure(PackageBaseline.fromPubspec('- a\n'))?.message,
      startsWith('pubspec.yaml: '),
    );
  });
}
