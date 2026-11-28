import 'package:specstone_core/src/doc_model/models/doc_address.dart';
import 'package:specstone_core/src/doc_model/records_root.dart'
    show projectPathOfDocPath;
import 'package:specstone_core/src/doc_model/reference_grammar.dart'
    show readDocAddress;
import 'package:specstone_core/src/document_writing/moved_paths.dart'
    show relativeHref;
import 'package:specstone_core/src/index_query/cite_resolution.dart';
import 'package:specstone_core/src/templates/merged_set.dart';

/// What a doc address written as a link target names: the path that
/// replaces it, when one doc answers.
sealed class AddressHrefFix;

/// One doc: [path] is relative to the linking doc's folder, each segment
/// URI-encoded, with `#<heading anchor>` when its section holds the key.
/// [missingKey] is the key, when the doc lacks a section keyed so.
final class AddressHrefPath extends AddressHrefFix {
  new(this.path, {this.missingKey});

  final String path;
  final String? missingKey;
}

/// Two or more docs, by DocPath in tree order.
final class AddressHrefAmbiguous extends AddressHrefFix {
  new(this.docPaths);

  final List<String> docPaths;
}

/// The linking doc itself, named without a section the doc holds: a path to it
/// would be a link to itself, which `link_self` reports.
final class AddressHrefSelf extends AddressHrefFix;

/// No doc the linking doc reaches.
final class AddressHrefUnresolved extends AddressHrefFix;

/// Returns the address [target] reads as when its type id names a doc type
/// of [set], else null.
DocAddress? docAddressHrefOf(String target, MergedSet set) {
  final address = readDocAddress(target);
  final typeId = address.typeId;
  if (typeId == null || !address.isName || set.lookup(typeId) == null) {
    return null;
  }
  return address;
}

/// Returns what [address], a link target of the doc at [fromDocPath], names
/// in [tree]: `tree.named(body, typeId:, fromDocPath:)`, then the section of
/// its key from `tree.sectionsOf`.
AddressHrefFix fixOfAddressHref(
  IndexCiteTree tree,
  String fromDocPath,
  DocAddress address,
) {
  final docs = tree.named(
    address.body,
    typeId: address.typeId,
    fromDocPath: fromDocPath,
  );
  if (docs.isEmpty) return AddressHrefUnresolved();
  if (docs.length > 1) {
    return AddressHrefAmbiguous([for (final doc in docs) doc.docPath]);
  }
  final docPath = docs.single.docPath;
  final path = relativeHref(
    projectPathOfDocPath(fromDocPath),
    projectPathOfDocPath(docPath),
  ).split('/').map(Uri.encodeComponent).join('/');
  final key = address.sectionKey;
  final isSelf = docPath == fromDocPath;
  if (key == null || key.isEmpty) {
    return isSelf ? AddressHrefSelf() : AddressHrefPath(path);
  }
  for (final section in tree.sectionsOf(docPath)) {
    if (section.key == key) return AddressHrefPath('$path#${section.anchor}');
  }
  return isSelf ? AddressHrefSelf() : AddressHrefPath(path, missingKey: key);
}
