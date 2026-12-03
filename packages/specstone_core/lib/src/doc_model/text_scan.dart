import 'package:specstone_core/src/doc_model/models/text_scan.dart';

const _lf = 0x0A;

/// Returns the `\n` count and the surrogate pair count of [text] in one pass.
///
/// The code points of [text] are its length minus the pairs.
TextScan scanText(String text) {
  var breaks = 0;
  var pairs = 0;
  var afterHigh = false;
  for (var i = 0; i < text.length; i++) {
    final unit = text.codeUnitAt(i);
    if (unit == _lf) breaks++;
    if (afterHigh && unit >= 0xDC00 && unit <= 0xDFFF) pairs++;
    afterHigh = unit >= 0xD800 && unit <= 0xDBFF;
  }
  return TextScan(breaks: breaks, pairs: pairs);
}

/// Returns the count of lines of [text], blank or not, a final empty line
/// excluded.
int lineCountOf(String text) {
  if (text.isEmpty) return 0;
  final breaks = scanText(text).breaks;
  return text.endsWith('\n') ? breaks : breaks + 1;
}

/// Returns the lines of [lfText] without their `\n` and with no final empty
/// line.
List<String> lfLinesOf(String lfText) {
  final lines = lfText.isEmpty ? <String>[] : lfText.split('\n');
  if (lines.isNotEmpty && lines.last.isEmpty) lines.removeLast();
  return lines;
}
