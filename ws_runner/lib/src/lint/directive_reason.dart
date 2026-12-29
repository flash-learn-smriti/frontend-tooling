/// The separator between a directive's rule and its reason: an em dash, an en
/// dash, `--` or `-`.
final RegExp directiveSeparator = RegExp(r'^(—|–|--|-)\s*');

/// A reason that cites the workflow that produced it instead of the code.
final RegExp workflowCitation = RegExp(
  r"\b(?:plans?|plan's|step's|chains?|briefs?|specs?)\b"
  r'|\b(?:the|this) step\b(?!\s+failure)',
  caseSensitive: false,
);
