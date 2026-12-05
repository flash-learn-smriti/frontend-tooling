import 'package:freezed_annotation/freezed_annotation.dart';

part 'dep_entry.freezed.dart';

@freezed
abstract class DepEntry with _$DepEntry {
  const factory DepEntry({
    required String name,
    String? constraint,
    @Default(false) bool dev,
  }) = _DepEntry;
  const DepEntry._();

  static DepEntry? parse(String raw) {
    if (raw.contains('{') || raw.startsWith('override:')) {
      return null;
    }
    final bool dev = raw.startsWith('dev:');
    final String body = dev ? raw.substring(4) : raw;
    final int colon = body.indexOf(':');
    final String name = colon < 0 ? body : body.substring(0, colon);
    final String? constraint = colon < 0 ? null : body.substring(colon + 1);
    if (!_name.hasMatch(name)) {
      return null;
    }
    if (constraint != null && !_constraint.hasMatch(constraint)) {
      return null;
    }
    return DepEntry(name: name, constraint: constraint, dev: dev);
  }

  static final RegExp _name = RegExp(r'^[a-z_][a-z0-9_]*$');
  static const String _v = r'\d+\.\d+\.\d+(-[0-9A-Za-z.]+)?(\+[0-9A-Za-z.]+)?';
  static final RegExp _constraint = RegExp(
    '^(any|$_v|\\^$_v|(>=|>|<=|<)$_v( (>=|>|<=|<)$_v)?)\$',
  );

  String get descriptor => '${dev ? 'dev:' : ''}$name:${constraint ?? 'any'}';
}
