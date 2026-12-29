final RegExp _generatedOpen = RegExp(r'^<!-- generated:[a-z]+ -->$');
const String _generatedClose = '<!-- /generated -->';

/// What a line of a document is: checked prose, a generated-block body, or
/// a delimiter, fence or code line that is not checked.
enum DocRegion { prose, generated, skipped }

/// Tracks fenced code and generated blocks while a document is read line by line.
class DocBlocks {
  bool _fenced = false;
  bool _generated = false;

  DocRegion region(String trimmed) {
    if (trimmed.startsWith('```') || trimmed.startsWith('~~~')) {
      _fenced = !_fenced;
      return DocRegion.skipped;
    }
    if (_fenced) {
      return DocRegion.skipped;
    }
    if (_generatedOpen.hasMatch(trimmed)) {
      _generated = true;
      return DocRegion.skipped;
    }
    if (trimmed == _generatedClose) {
      _generated = false;
      return DocRegion.skipped;
    }
    return _generated ? DocRegion.generated : DocRegion.prose;
  }
}
