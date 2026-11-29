import 'package:specstone_core/src/templates/template_fault.dart';
import 'package:specstone_core/src/templates/yaml_reader.dart';
import 'package:yaml/yaml.dart';

/// The config key of the `check` settings map.
const checkKey = 'check';

/// The config key of the budget of one Node parse run, in seconds.
const mermaidParseTimeoutKey = 'mermaid_parse_timeout_seconds';

const int _maxInt = 0x7fffffffffffffff;

/// The largest second count a [Duration] holds.
const int _maxSeconds = _maxInt ~/ Duration.microsecondsPerSecond;

final _digitsOnly = RegExp(r'^[0-9]+$');

/// The settings of `check:`.
final class CheckSettings {
  const new({this.mermaidParseTimeout});

  /// The settings of a config with no `check:` key.
  static const CheckSettings defaults = CheckSettings();

  /// Reads the `check:` key of the config [map].
  ///
  /// Throws `unknown_value` for a `check` that is not a map and for a budget
  /// that is not a positive integer, and `unknown_key` for a key other than the
  /// budget. A budget past `int` range reads as the largest second count a
  /// `Duration` holds.
  static CheckSettings fromConfig(YamlMap map, {required String file}) {
    final settings = optionalValue<YamlMap>(map, checkKey, file: file);
    if (settings == null) return defaults;
    checkKeys(
      settings,
      {mermaidParseTimeoutKey},
      file: file,
      format: 'config',
      prefix: '$checkKey.',
    );
    final seconds = _readSeconds(settings, file: file);
    return CheckSettings(
      mermaidParseTimeout: seconds == null
          ? null
          : Duration(seconds: seconds > _maxSeconds ? _maxSeconds : seconds),
    );
  }

  /// The budget of one Node parse run; null when the key or the map is absent
  /// or null.
  final Duration? mermaidParseTimeout;
}

int? _readSeconds(YamlMap settings, {required String file}) {
  final node = settings.nodes[mermaidParseTimeoutKey];
  if (node is YamlScalar &&
      node.value is double &&
      _digitsOnly.hasMatch(node.span.text)) {
    return _maxSeconds;
  }
  final value = optionalValue<int>(
    settings,
    mermaidParseTimeoutKey,
    file: file,
    prefix: '$checkKey.',
  );
  if (value == null) return null;
  if (value > 0) return value;
  throw TemplateFault(
    FaultCode.unknownValue,
    'the key $mermaidParseTimeoutKey must be a positive whole number',
    file: file,
    key: '$checkKey.$mermaidParseTimeoutKey',
  );
}
