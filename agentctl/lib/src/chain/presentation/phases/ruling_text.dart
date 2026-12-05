const String correctedNote = 'The test has been corrected accordingly.';

String rulingText(Map<String, Object?> entry) {
  final Object? ruling = entry['ruling'];
  final Object? amendment = entry['amendment'];
  final String base =
      '**${_field(ruling, 'verdict')}** (${_field(ruling, 'authority')}): '
      '${_field(ruling, 'reasoning')}\n\n${_field(ruling, 'instructions')}';
  if (amendment is! Map) {
    return base;
  }
  final String sha = _field(amendment, 'sha');
  final String sha8 = sha.length > 8 ? sha.substring(0, 8) : sha;
  return '$base\n\n**Amendment** (`$sha8`): ${_field(amendment, 'summary')}';
}

String _field(Object? map, String key) {
  final Object? value = map is Map ? map[key] : null;
  return value is String ? value : '';
}
