import 'package:freezed_annotation/freezed_annotation.dart';

part 'dep_entry.freezed.dart';

@freezed
abstract class DepEntry with _$DepEntry {
  const DepEntry._();

  const factory DepEntry({
    required String name,
    String? constraint,
    @Default(false) bool dev,
  }) = _DepEntry;

  /// `[dev:]name[:constraint]`; null for anything else.
  static DepEntry? parse(String raw) {
    if (raw.contains('{') || raw.startsWith('override:')) return null;
    final dev = raw.startsWith('dev:');
    final body = dev ? raw.substring(4) : raw;
    final colon = body.indexOf(':');
    final name = colon < 0 ? body : body.substring(0, colon);
    final constraint = colon < 0 ? null : body.substring(colon + 1);
    if (!_name.hasMatch(name)) return null;
    if (constraint != null && !_constraint.hasMatch(constraint)) return null;
    return DepEntry(name: name, constraint: constraint, dev: dev);
  }

  static final _name = RegExp(r'^[a-z_][a-z0-9_]*$');
  static const _v = r'\d+\.\d+\.\d+(-[0-9A-Za-z.]+)?(\+[0-9A-Za-z.]+)?';
  static final _constraint = RegExp(
    '^(any|$_v|\\^$_v|(>=|>|<=|<)$_v( (>=|>|<=|<)$_v)?)\$',
  );

  /// What `pub add` takes: `[dev:]name:constraint`, `any` for a bare name.
  String get descriptor => '${dev ? 'dev:' : ''}$name:${constraint ?? 'any'}';
}
