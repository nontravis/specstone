// The file contents are plan literals kept as written; one link has no space.
// ignore_for_file: lines_longer_than_80_chars, missing_whitespace_between_adjacent_strings

import 'dart:io';

import 'package:specstone_core/src/index_query/doc_index.dart';
import 'package:specstone_core/src/index_query/index_store.dart';
import 'package:specstone_core/src/index_query/read_session.dart';
import 'package:specstone_core/src/templates/template_resolver.dart';
import 'package:test/test.dart';

import 'rulebook_fixture.dart';
import 'shipped_pins.dart';
import 'temp_tree.dart';

/// The project every index and query test reads.
///
/// Keys are paths relative to the project root; values use LF line ends.
final loginProject = <String, String>{
  '.specstone/config.yaml': shippedPinsConfig(),
  ...rulebookLayers,
  'docs/prds/PROJECT.md':
      '---\nowner: Owner\n---\n\n# Project context\n\n## Project name\nLogin demo\n\n'
      '## Role\n- `Owner` — the solo builder who owns the docs.\n\n## Out-of-scope\n- Billing — not planned\n\n'
      '## Domain glossary\n- **Doc** — one markdown file under the docs root\n',
  'docs/prds/FEATURES.md': '# Feature index\n\n## Systems\n- Login\n',
  'docs/prds/GNFR.md':
      '# Global non-functional requirements\n\n## Performance\nN/A — no budget yet\n\n'
      '## Security\n- Store no password in plain text.\n',
  'docs/specs/TECH_STACK.md': '# Tech stack\n\n## Stack\n| Slot | Choice |\n|------|--------|\n| Language | Dart |\n',
  'docs/prds/features/f01_login/FEATURE.md':
      '---\nvision:\n  - PV-01\nslug:\n  - sign-in\n---\n\n# Login\n\n'
      '## Problem\nUsers sign in with an email and a password.\n\n## Out-of-scope\n- Social sign-in — not planned\n',
  'docs/prds/features/f01_login/us01_email_login/USER_STORY.md':
      '---\ndraft: true\ngoals:\n'
      '  - PG-01\npersona:\n  - buyer\n---\n\n'
      '# Agent signs in with email\n\n## Use Case\nSign in with an email. See [password rules]'
      '(../../../references/password_rules/REFERENCE.md).\n\n## Acceptance Criteria\n'
      '- Given the system will lock the account after five failed sign-ins\n',
  'docs/prds/features/f01_login/us01_email_login/fr01_validate_credentials.md':
      '---\nverify_method: test\n---\n\n# Validate credentials\n\n## Statement\nThe system shall check the email and the password. See the '
      '[story](USER_STORY.md).\n\n## Edge cases\n<!-- fill in later -->\n1. E01 — A wrong password → refused.\n',
  'docs/prds/features/f01_login/us01_email_login/fr02_lock_after_failures.md':
      '---\nverify_method: test\n---\n\n# Lock after failures\n\n## Statement\nThe system shall lock the account for 15 minutes after five failed '
      'sign-ins.\n\n## Rationale\nN/A\n',
  'docs/prds/features/f01_login/us01_email_login/nf01_login_latency.md':
      '# Login latency\n\n## Statement\n'
      'The system shall answer a sign-in within 300 ms.\n',
  'docs/prds/features/f01_login/us02_reset_password/USER_STORY.md': '---\nslug:\n  - reset\n---\n\n# Agent resets a password\n\n## Use Case\nReset it.\n',
  'docs/prds/features/f01_login/us02_reset_password/fr01_send_reset_link.md':
      '# Send a reset link\n\n'
      '## Statement\nThe system shall mail a link.\n',
  'docs/specs/f01_login/ARCHITECTURE.md':
      '# Login architecture\n\n'
      '## Components\n| Component | Responsibility |\n|-----------|----------------|\n'
      '| Login form | Collects the email and the password |\n\n## Tier-2 decisions\nN/A — one local user\n',
  'docs/specs/f01_login/API.md':
      '# Login API\n\n## Operations\n- sign in\n\n## Errors\n- locked\n',
  'docs/specs/f01_login/DOMAIN.md':
      '# Login domain\n\n## Entities\n- Account\n',
  'docs/prds/features/f02_signup/FEATURE.md':
      '---\nstatus: planned\n---\n\n# Sign up\n\n## Problem\nNew users.\n',
  'docs/prds/features/f02_signup/us01_create_account/USER_STORY.md': '---\nslug:\n  - signup\n---\n\n# Agent creates an account\n\n## Use Case\nCreate one.\n',
  'docs/prds/features/f02_signup/us01_create_account/fr01_store_account.md':
      '---\nverify_method: test\n---\n\n# Store the account\n\n'
      '## Statement\nThe system shall store it.\n',
  'docs/specs/f02_signup/ARCHITECTURE.md':
      '# Sign-up architecture\n\n'
      '## Components\n| Component | Responsibility |\n|---|---|\n| Form | Takes the email |\n',
  'docs/specs/topics/auth_tokens.md':
      '---\ncovers:\n  - app/lib/src/tokens/\n---\n\n# Auth tokens\n\n## Purpose\n'
      'Hold tokens.\n',
  'docs/prds/personas/buyer/PERSONA.md':
      '---\nrole: Buyer\npriority: primary\nbasis: proto\n---\n\n# Buyer\n\n'
      '## Snapshot\nBuys things.\n',
  'docs/prds/personas/buyer/ANTI_PERSONA.md':
      '# Buyer anti-persona\n\n## Snapshot\nAbuses refunds.\n',
  'docs/prds/references/password_rules/REFERENCE.md':
      '# Password rules\n\n## Summary\nTwelve characters at least.\n',
  'docs/prds/d01_context.md':
      '# D-01 — Project context\n\n## Project name\n- **Human:** Specstone\n'
      '- **Code:** `specstone`\n\n## Project vision\nOne SDD system; ค้นหา เอกสาร\n',
  'docs/README.md': '# Readme\n\nStart here.\n',
  'docs/specs/schema.dbml': 'Table accounts {}\n',
  'docs/specs/api.apidog.json': '{}\n',
  'app/lib/main.dart': '',
  'app/lib/src/login/credential_validator.dart': '',
  'app/lib/src/login/sign_in_page.dart': '',
  'app/lib/src/login/login_form.dart': '',
  'app/lib/src/signup/account_store.dart': '',
  'app/lib/src/tokens/token_store.dart': '',
};

/// The records of the two features of [loginProject]: the statuses and the
/// code the stories and FRs held before the pack moved them into records.
///
/// Keys are paths relative to the project root; a test adds them as `extra`.
const loginRecords = <String, String>{
  '.specstone/records/f01_login/IMPLEMENTATION.md':
      "---\nstatuses:\n  - 'email_login:planned'\n"
      "  - 'email_login/validate_credentials:implemented'\n"
      "  - 'email_login/lock_after_failures:planned'\n"
      "  - 'reset_password:planned'\nimplements:\n"
      "  - 'email_login:app/lib/src/login/sign_in_page.dart:SignInPage'\n"
      "  - 'email_login/validate_credentials:app/lib/src/login/credential_validator.dart:CredentialValidator'\n"
      'covers:\n  - app/lib/src/login/\n'
      '---\n\n# Login implementation\n',
  '.specstone/records/f02_signup/IMPLEMENTATION.md':
      "---\nstatuses:\n  - 'create_account:implemented'\n"
      "  - 'create_account/store_account:implemented'\nimplements:\n"
      "  - 'create_account/store_account:app/lib/src/signup/account_store.dart:AccountStore'\n"
      'covers:\n  - app/lib/src/signup/\n'
      '---\n\n# Sign-up implementation\n',
};

/// Writes [loginProject] under a new temp folder and returns that folder.
///
/// A key in [extra] replaces or adds a file.
Future<Directory> writeLoginProject({Map<String, String> extra = const {}}) =>
    writeTree({...loginProject, ...extra});

/// The FEATURE.md of `f01_login`, relative to the project root.
const featureKey = 'docs/prds/features/f01_login/FEATURE.md';

/// The DocPath of [featureKey].
const featureDoc = 'prds/features/f01_login/FEATURE.md';

/// Opens a [ReadSession] on [project] with the built-in doc types.
///
/// Registers no teardown, so it also runs inside `Isolate.run`; the caller
/// closes the session. [fillSearchRows] opens it for a search.
ReadSession openSession(
  Directory project, {
  Duration busyTimeout = indexBusyTimeout,
  bool fillSearchRows = false,
  Directory? workingDirectory,
}) => ReadSession.open(
  templates: TemplateResolver(),
  workingDirectory: workingDirectory ?? project,
  homeDirectory: null,
  busyTimeout: busyTimeout,
  fillSearchRows: fillSearchRows,
);

/// Opens a session on [loginProject] with [extra] files and returns its index.
///
/// A key in [extra] replaces or adds a file. `addTearDown` closes the session.
Future<DocIndex> indexWith([Map<String, String> extra = const {}]) async {
  final session = openSession(await writeLoginProject(extra: extra));
  addTearDown(session.close);
  return session.index;
}

/// Opens a session as [indexWith] does, with its search rows filled.
Future<DocIndex> searchIndexWith([Map<String, String> extra = const {}]) async {
  final session = openSession(
    await writeLoginProject(extra: extra),
    fillSearchRows: true,
  );
  addTearDown(session.close);
  return session.index;
}
