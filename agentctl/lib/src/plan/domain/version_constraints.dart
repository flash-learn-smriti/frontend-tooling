import 'package:pub_semver/pub_semver.dart';

/// ponytail: Text that `pub_semver` cannot parse is compared trimmed instead of
/// as a version constraint.
bool sameConstraint(String a, String b) {
  try {
    return VersionConstraint.parse(a) == VersionConstraint.parse(b);
  } on FormatException {
    return a.trim() == b.trim();
  }
}
