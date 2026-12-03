/// The lead of every line that names a command to run.
const runPrefix = 'run: ';

/// Returns the line that tells the reader to run [command].
String runLine(String command) => '$runPrefix$command';

final _plainWord = RegExp(r'^[\w@%+=:,./#-]+$');

/// Returns [value] as one shell word: as it is when it holds only plain
/// characters, else in single quotes.
///
/// A leading `#` starts a comment, so it is quoted; `~` is no plain character.
String shellWord(String value) =>
    _plainWord.hasMatch(value) && !value.startsWith('#')
    ? value
    : "'${value.replaceAll("'", r"'\''")}'";

/// Returns `specstone <words>`, each word quoted when it needs it.
String specstoneCommand(Iterable<String> words) =>
    ['specstone', ...words.map(shellWord)].join(' ');

/// Returns the command that records [fingerprint] for [label] in the doc at
/// [address].
String stampCommand(String address, String label, String fingerprint) =>
    specstoneCommand(['set', address, '--stamp', '$label=$fingerprint']);

/// Returns the command that approves the doc at [address].
String approveCommand(String address) => specstoneCommand(['approve', address]);

/// Returns the command that lays out the file or folder at [path].
String formatCommand(String path) => specstoneCommand(['format', path]);
