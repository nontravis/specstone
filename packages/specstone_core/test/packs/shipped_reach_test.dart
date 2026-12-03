import 'package:specstone_core/src/templates/merged_doc_type.dart';
import 'package:specstone_core/src/templates/merged_set.dart';
import 'package:specstone_core/src/templates/shipped_pack_files.dart';
import 'package:specstone_core/src/templates/template_resolver.dart';
import 'package:test/test.dart';

import '../helpers/marketing.dart';
import '../helpers/prd_core.dart';

/// The doc types each shipped pack marks with `reach: link` or
/// `reach: on_demand`.
const _packReach = <String, Map<TypeReach, Set<String>>>{
  'prd-core': {
    TypeReach.link: {'persona', 'anti_persona', 'measurement', 'reference'},
    TypeReach.onDemand: {'features', 'group_features', 'journey', 'competitor'},
  },
  'software-tech': {
    TypeReach.link: {'decision'},
    TypeReach.onDemand: {},
  },
  'software-design-system': {
    TypeReach.link: {
      'tokens',
      'color',
      'typography',
      'spacing',
      'shape',
      'motion',
      'elevation',
      'theme',
      'icon',
      'content',
      'layout',
      'accessibility',
      'ui_pattern',
    },
    TypeReach.onDemand: {'guidelines', 'contributing', 'setup', 'discovery'},
  },
  'marketing': {
    TypeReach.link: {
      'audience',
      'messaging',
      'channel',
      'loyalty',
      'lifecycle',
      'content_pillars',
      'voice',
      'positioning',
    },
    TypeReach.onDemand: {},
  },
  'personal-branding': {
    TypeReach.link: {'offer', 'proof', 'relationships', 'story', 'voice'},
    TypeReach.onDemand: {},
  },
};

List<String> _shippedPackNames() => {
  for (final key in shippedPackFiles.keys) key.substring(0, key.indexOf('/')),
}.toList()..sort();

/// Returns [pack] and every pack it extends, nearest first.
List<String> _chainOf(TemplateResolver resolver, String pack) {
  final chain = <String>[];
  String? next = pack;
  while (next != null) {
    chain.add(next);
    next = resolver.availableManifests([
      next,
    ], homeDirectory: null)[next]!.extendsPack;
  }
  return chain;
}

MergedSet _resolve(TemplateResolver resolver, String pack) => resolver
    .resolveCarried(packNames: _chainOf(resolver, pack), homeDirectory: null);

void main() {
  final resolver = TemplateResolver();

  test('a shipped doc type its pack marks by reach carries that reach', () {
    expect(_packReach.keys, everyElement(isIn(_shippedPackNames())));
    for (final MapEntry(key: pack, value: byReach) in _packReach.entries) {
      final set = _resolve(resolver, pack);
      for (final MapEntry(key: reach, value: ids) in byReach.entries) {
        for (final id in ids) {
          expect(
            set.reachOf(prdCoreDocType(set, id)),
            reach,
            reason: '$pack $id',
          );
        }
      }
    }
  });

  test('each shipped pack with the packs it builds on gives every doc type a '
      'reach', () {
    for (final name in _shippedPackNames()) {
      final set = _resolve(resolver, name);
      for (final type in set.docTypes) {
        expect(
          set.reachOf(type),
          isNot(TypeReach.undeclared),
          reason: '$name ${type.id}',
        );
      }
    }
  });

  test('with every shipped pack, no doc type writes reach beside a key that '
      'brings it in', () async {
    final set = await resolveMarketing(shippedPackVersions().keys.toList());
    for (final type in set.docTypes) {
      if (set.reachOf(type) != TypeReach.keys) continue;
      expect(type.reach, isNull, reason: type.id);
    }
  });
}
