import 'dart:io';

import 'package:specstone_core/src/consistency_check/check_context.dart';
import 'package:specstone_core/src/consistency_check/finding.dart';
import 'package:specstone_core/src/index_query/indexed_doc.dart';
import 'package:specstone_core/src/index_query/item_links.dart';
import 'package:specstone_core/src/index_query/link_places.dart'
    show textFreeLinkOf;
import 'package:specstone_core/src/index_query/models/cited_section.dart';
import 'package:specstone_core/src/index_query/models/indexed_link.dart';
import 'package:specstone_core/src/index_query/models/link_cite.dart';
import 'package:specstone_core/src/index_query/models/link_place.dart';
import 'package:specstone_core/src/templates/merged_doc_type.dart';

const _personalPackPrefix = '~/';

/// Yields one finding per merged doc type, in set order, that declares no way
/// into a bundle: no `parent`, `bundle`, `bundle_with` field, or `reach`.
///
/// Each finding sits at line 1 of the highest layer's file.
Iterable<Finding> undeclaredReachTypes(CheckContext context) sync* {
  for (final type in context.set.docTypes) {
    if (context.set.reachOf(type) != TypeReach.undeclared) continue;
    yield Finding(
      kind: FindingKind.docTypeReachUndeclared,
      path: _layerPath(context, type),
      line: 1,
      keys: {'type': type.id},
      message:
          'doc type ${type.id} declares no way into a bundle; set parent, '
          'bundle, a bundle_with field, or reach',
    );
  }
}

String _layerPath(CheckContext context, MergedDocType type) {
  final file = type.files.last;
  final home = context.homeDirectory;
  if (home == null || !file.startsWith(_personalPackPrefix)) return file;
  return File.fromUri(
    home.uri.resolve(file.substring(_personalPackPrefix.length)),
  ).path;
}

/// Yields one `doc_unreached` finding for [doc] when its type's reach is `link`
/// and no bundle doc holds a link to it that `context` follows.
///
/// An untyped doc, and a doc of any other reach, yield nothing. The finding
/// sits at line 1.
Iterable<Finding> checkDocReach(CheckContext context, IndexedDoc doc) sync* {
  final type = context.typeOf(doc);
  if (type == null || context.set.reachOf(type) != TypeReach.link) return;
  if (_reachedPathsOf(context).contains(doc.docPath)) return;
  yield context.finding(
    doc,
    FindingKind.docUnreached,
    line: 1,
    message: _unreachedMessage,
  );
}

const _unreachedMessage =
    'no doc a bundle picks links this doc; link it from the feature, story, '
    "FR, or spec doc that uses it, or set its doc type's reach to on_demand";

/// The DocPaths of the link-reach docs a bundle doc links so that `context`
/// follows the link, read once per run.
final _reachedOf = Expando<Set<String>>();

Set<String> _reachedPathsOf(CheckContext context) =>
    _reachedOf[context] ??= _followedLinkReachPaths(context);

/// Returns the DocPaths of the link-reach docs that a link of a bundle doc
/// names as a follow reads it: a link whose cite [LinkCite.isFollowed].
///
/// Only a bundle doc the index stores a link into a link-reach doc for is
/// read, from the index, so no doc file is read.
Set<String> _followedLinkReachPaths(CheckContext context) {
  final index = context.index;
  final sources = {
    for (final IndexedLink(:source, :target) in index.links())
      if (index.at(target) case final doc?
          when _reachIs(context, doc, TypeReach.link))
        source,
  };
  final held = <String, List<CitedSection>>{};
  final reached = <String>{};
  for (final path in sources) {
    final source = index.at(path);
    if (source == null || !_reachIs(context, source, TypeReach.keys)) continue;
    for (final place in context.contentOf(source).lineFacts.links) {
      final target = index.at(place.target);
      if (target == null || reached.contains(target.docPath)) continue;
      if (!_reachIs(context, target, TypeReach.link)) continue;
      if (_citeOf(context, place, target, held).isFollowed) {
        reached.add(target.docPath);
      }
    }
  }
  return reached;
}

/// Returns what [place], a link into [target], cites, as [classifyLink] reads
/// it; [held] keeps each target's sections as [citedSectionsOf] reads them.
///
/// The link's text only tells an item link from a section link, and a follow
/// prints both, so the link is read without its stored text.
LinkCite _citeOf(
  CheckContext context,
  LinkPlace place,
  IndexedDoc target,
  Map<String, List<CitedSection>> held,
) {
  final content = context.contentOf(target);
  final anchor = place.anchor;
  return classifyLink(
    textFreeLinkOf(place),
    target: anchor == null || anchor.isEmpty
        ? null
        : anchorTargetOf(content.lineFacts, anchor),
    sectionAt: (at) {
      final sections = held[target.docPath] ??= citedSectionsOf(
        content,
        context.typeOf(target),
      );
      return at < sections.length ? sections[at] : null;
    },
  );
}

bool _reachIs(CheckContext context, IndexedDoc doc, TypeReach reach) {
  final type = context.typeOf(doc);
  return type != null && context.set.reachOf(type) == reach;
}
