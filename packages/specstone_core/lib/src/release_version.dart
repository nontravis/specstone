/// The form of a Specstone version, unanchored so the install scripts copy it.
///
/// Semver 2.0.0 without build metadata, ASCII classes only. Dart readers of
/// untrusted text parse through [ReleaseVersion.tryParse].
const String releaseVersionPattern =
    r'(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)'
    '(-(0|[1-9][0-9]*|[0-9]*[A-Za-z-][0-9A-Za-z-]*)'
    r'(\.(0|[1-9][0-9]*|[0-9]*[A-Za-z-][0-9A-Za-z-]*))*)?';

final RegExp _field = RegExp(r'^(0|[1-9][0-9]*)$');
final RegExp _identifier = RegExp(
  r'^(0|[1-9][0-9]*|[0-9]*[A-Za-z-][0-9A-Za-z-]*)$',
);
final RegExp _digitsOnly = RegExp(r'^[0-9]+$');

/// A version in the [releaseVersionPattern] form, ordered by semver precedence.
///
/// The fields stay digit strings: a field or identifier of any length
/// compares in linear time, and no regex repeats a group over the text.
final class ReleaseVersion implements Comparable<ReleaseVersion> {
  new _(this._text, this._fields, this._preRelease);

  /// Parses [text] when the whole text is the form, else returns null.
  static ReleaseVersion? tryParse(String text) {
    final dash = text.indexOf('-');
    final fields = (dash < 0 ? text : text.substring(0, dash)).split('.');
    if (fields.length != 3 || !fields.every(_field.hasMatch)) return null;
    final preRelease = dash < 0
        ? const <String>[]
        : text.substring(dash + 1).split('.');
    if (!preRelease.every(_identifier.hasMatch)) return null;
    return ReleaseVersion._(text, fields, preRelease);
  }

  final String _text;
  final List<String> _fields;
  final List<String> _preRelease;

  /// The first numeric field as parsed: no leading zero, any length.
  String get major => _fields[0];

  /// The second numeric field as parsed: no leading zero, any length.
  String get minor => _fields[1];

  /// Whether a pre-release part follows the three numeric fields.
  bool get isPreRelease => _preRelease.isNotEmpty;

  @override
  int compareTo(ReleaseVersion other) {
    for (var i = 0; i < _fields.length; i++) {
      final order = _compareNumbers(_fields[i], other._fields[i]);
      if (order != 0) return order;
    }
    if (isPreRelease != other.isPreRelease) return isPreRelease ? -1 : 1;
    final shared = _preRelease.length < other._preRelease.length
        ? _preRelease.length
        : other._preRelease.length;
    for (var i = 0; i < shared; i++) {
      final order = _compareIdentifier(_preRelease[i], other._preRelease[i]);
      if (order != 0) return order;
    }
    return _preRelease.length.compareTo(other._preRelease.length);
  }

  /// Orders this `agent_files_version` stamp against [other] as [compareTo]
  /// does, except that a dev Version and a full release of its base line
  /// compare equal.
  int compareAsStamp(ReleaseVersion other) =>
      _isDevOfLineOf(other) || other._isDevOfLineOf(this)
      ? 0
      : compareTo(other);

  /// Whether this is `<MAJOR>.<MINOR>.0-dev.<N>` and [release] is a full
  /// release `<MAJOR>.<MINOR - 1>.<any>`.
  bool _isDevOfLineOf(ReleaseVersion release) =>
      _fields[2] == '0' &&
      _preRelease.length == 2 &&
      _preRelease[0] == 'dev' &&
      _digitsOnly.hasMatch(_preRelease[1]) &&
      !release.isPreRelease &&
      release._fields[0] == _fields[0] &&
      _fields[1] == _incremented(release._fields[1]);

  @override
  String toString() => _text;
}

int _compareIdentifier(String a, String b) {
  final aIsNumber = _digitsOnly.hasMatch(a);
  final bIsNumber = _digitsOnly.hasMatch(b);
  if (aIsNumber && bIsNumber) return _compareNumbers(a, b);
  if (aIsNumber != bIsNumber) return aIsNumber ? -1 : 1;
  return a.compareTo(b);
}

/// Compares two digit strings without a leading zero by value: the longer is
/// the greater, equal lengths compare digit by digit.
int _compareNumbers(String a, String b) =>
    a.length == b.length ? a.compareTo(b) : a.length.compareTo(b.length);

/// Adds one to a digit string without a leading zero, in one pass from the
/// last digit: `'9'` gives `'10'`, `'199'` gives `'200'`.
String _incremented(String digits) {
  var last = digits.length - 1;
  while (last >= 0 && digits[last] == '9') {
    last--;
  }
  final zeros = '0' * (digits.length - last - 1);
  if (last < 0) return '1$zeros';
  final bumped = String.fromCharCode(digits.codeUnitAt(last) + 1);
  return '${digits.substring(0, last)}$bumped$zeros';
}
