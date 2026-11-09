import 'package:pub_semver/pub_semver.dart';

/// Whether [a] and [b] allow the same versions; text pub_semver cannot
/// parse is compared trimmed.
bool sameConstraint(String a, String b) {
  try {
    return VersionConstraint.parse(a) == VersionConstraint.parse(b);
  } on FormatException {
    return a.trim() == b.trim();
  }
}
