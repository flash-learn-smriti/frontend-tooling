/// What follows a ruling the red-fix has acted on.
const correctedNote = 'The test has been corrected accordingly.';

/// The ruling text of one `disputes.json` entry
/// `{dispute, ruling, amendment?}`.
String rulingText(Map<String, Object?> entry) {
  final ruling = entry['ruling'];
  final amendment = entry['amendment'];
  final base =
      '**${_field(ruling, 'verdict')}** (${_field(ruling, 'authority')}): '
      '${_field(ruling, 'reasoning')}\n\n${_field(ruling, 'instructions')}';
  if (amendment is! Map) return base;
  final sha = _field(amendment, 'sha');
  final sha8 = sha.length > 8 ? sha.substring(0, 8) : sha;
  return '$base\n\n**Amendment** (`$sha8`): ${_field(amendment, 'summary')}';
}

String _field(Object? map, String key) {
  final value = map is Map ? map[key] : null;
  return value is String ? value : '';
}
