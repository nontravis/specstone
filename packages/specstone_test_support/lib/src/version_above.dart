/// Returns `'<major + 1>.0.0'` for a semver [version], pre-release or not.
///
/// Callers pass `specstoneVersion`, so this package imports no core.
String versionAbove(String version) {
  final major = int.parse(version.split(RegExp('[.-]')).first);
  return '${major + 1}.0.0';
}

/// Returns `'<major>.<minor + 1>.0-dev.39'` for a semver [version], pre-release
/// or not: the dev Version of the next minor line.
String devOfNextLine(String version) {
  final fields = version.split(RegExp('[.-]'));
  return '${int.parse(fields[0])}.${int.parse(fields[1]) + 1}.0-dev.39';
}

/// Returns a skip reason when [version] carries a pre-release tag, else null.
///
/// A dev Version pairs with a full release only, so a test that needs that
/// pair against the binary's Version skips under a pre-release.
String? skipUnlessFullRelease(String version) => version.contains('-')
    ? 'the Version $version is a pre-release; a dev stamp pairs with a full '
          'release only'
    : null;
