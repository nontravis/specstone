/// A doc type's `reach` value, as a doc-type file writes it.
enum DocReach {
  link('link'),
  onDemand('on_demand');

  new(this.wire);

  /// The value as a doc-type file writes it.
  final String wire;
}

/// How the docs of a merged doc type get into a bundle.
enum TypeReach {
  /// A `parent`, a child type, a `bundle` mode, or a joining `bundle_with`
  /// field brings them; any `reach` value goes unread.
  keys,

  /// `reach: link`, with no key of [keys].
  link,

  /// `reach: on_demand`, with no key of [keys].
  onDemand,

  /// No key of [keys] and no `reach`.
  undeclared,
}
