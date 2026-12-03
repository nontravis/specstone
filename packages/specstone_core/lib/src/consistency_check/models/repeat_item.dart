/// One item that holds a repeated run.
final class RepeatItem {
  const new({
    required this.docPath,
    required this.name,
    required this.place,
    required this.line,
    required this.item,
  });

  final String docPath;
  final String name;

  /// Where the item sits, as `<type>:<name>#<section key>`.
  final String place;

  final int line;
  final String? item;
}
