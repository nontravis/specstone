Path: docs/designs/2026-12-05-backup-design.md, written.

Open questions: none.

Decisions failing a decided-line test:
- D1 fails the outside-command test: it rests on `git` and states only the success outcome; it names no outcome for
  a refusal or non-zero exit, a path `git` cannot reach, a run that stops part way, or a working folder
  other than the project root. It stays unmarked until the Owner settles each way.
