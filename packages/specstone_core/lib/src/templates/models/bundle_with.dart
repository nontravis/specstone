/// A field's `bundle_with` value: a boolean, or the bundle modes its inward
/// join runs in, each `query`, `implement`, or `design`.
final class BundleWith {
  /// `true` or `false`, as written.
  const new flag(bool this._written);

  /// A list of one or more bundle mode wires, as written.
  new modes(List<String> modes) : _written = List<String>.unmodifiable(modes);

  final Object _written;

  /// Whether the field joins the docs it links at all: `true` or a list.
  bool get joins => _written != false;

  /// The modes the inward join runs in: `{'design'}` for `true`, none for
  /// `false`, else the list's modes.
  Set<String> get inwardModes => switch (_written) {
    final List<String> modes => modes.toSet(),
    true => const {'design'},
    _ => const {},
  };

  /// Returns the boolean, or the list in its written order.
  Object toJson() => _written;
}
