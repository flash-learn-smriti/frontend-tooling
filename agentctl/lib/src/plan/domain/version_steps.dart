final RegExp _plain = RegExp(r'^\d+\.\d+\.\d+$');
final RegExp _built = RegExp(r'^\d+\.\d+\.\d+\+\d+$');

bool isVersion(String v, {required bool build}) =>
    (build ? _built : _plain).hasMatch(v) &&
    v.split(RegExp('[.+]')).every((String p) => int.tryParse(p) != null);

bool _wellFormed(String v) =>
    isVersion(v, build: false) || isVersion(v, build: true);

List<int> _core(String v) =>
    v.split('+').first.split('.').map(int.parse).toList();

int? _build(String v) => v.contains('+') ? int.parse(v.split('+').last) : null;

bool _bothWellFormed(String from, String to) =>
    _wellFormed(from) && _wellFormed(to);

bool isNextCore(String from, String to) {
  if (!_bothWellFormed(from, to)) {
    return false;
  }
  final [int fM, int fm, int fp] = _core(from);
  final [int tM, int tm, int tp] = _core(to);
  final bool sameMajor = tM == fM;
  final bool sameMinor = sameMajor && tm == fm;
  final bool nextPatch = sameMinor && tp == fp + 1;
  final bool nextMinor = sameMajor && tm == fm + 1 && tp == 0;
  final bool nextMajor = tM == fM + 1 && tm == 0 && tp == 0;
  return nextPatch || nextMinor || nextMajor;
}

bool isNextBuild(String from, String to) {
  if (!_wellFormed(from) || !_wellFormed(to)) {
    return false;
  }
  final int? f = _build(from);
  final int? t = _build(to);
  return f == null ? t == null : t == f + 1;
}
