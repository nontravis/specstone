/// A text split at its trailing `@<hash>`.
final class BaseSuffix {
  const new({required this.rest, required this.hash});

  /// The text before the `@<hash>`.
  final String rest;

  /// The 12 lowercase hex characters after the `@`.
  final String hash;
}
