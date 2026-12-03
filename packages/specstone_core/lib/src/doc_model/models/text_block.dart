/// A text block of a doc: its `text`, whether a `###` or deeper heading is the
/// block, and whether the block is one sentence cut no further.
final class TextBlock {
  const new({
    required this.text,
    required this.isHeading,
    this.isOwnSentence = false,
  });

  final String text;
  final bool isHeading;
  final bool isOwnSentence;
}
