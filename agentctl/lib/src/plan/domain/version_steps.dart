final _plain = RegExp(r'^\d+\.\d+\.\d+$');
final _built = RegExp(r'^\d+\.\d+\.\d+\+\d+$');

/// `major.minor.patch`, or with [build] `major.minor.patch+build`; digits only.
bool isVersion(String v, {required bool build}) =>
    (build ? _built : _plain).hasMatch(v);

bool _wellFormed(String v) =>
    isVersion(v, build: false) || isVersion(v, build: true);

List<int> _core(String v) =>
    v.split('+').first.split('.').map(int.parse).toList();

int? _build(String v) => v.contains('+') ? int.parse(v.split('+').last) : null;

/// [to]'s major.minor.patch is the next patch, minor or major of [from]'s.
bool isNextCore(String from, String to) {
  if (!_wellFormed(from) || !_wellFormed(to)) return false;
  final [fM, fm, fp] = _core(from);
  final [tM, tm, tp] = _core(to);
  return (tM == fM && tm == fm && tp == fp + 1) ||
      (tM == fM && tm == fm + 1 && tp == 0) ||
      (tM == fM + 1 && tm == 0 && tp == 0);
}

/// [to]'s build number is [from]'s plus one, or neither has one.
bool isNextBuild(String from, String to) {
  if (!_wellFormed(from) || !_wellFormed(to)) return false;
  final f = _build(from);
  final t = _build(to);
  return f == null ? t == null : t == f + 1;
}
