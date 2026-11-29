---
name: specstone-init
description: Use when the Owner wants a new Specstone project in a folder that holds no code, no docs, and no `.specstone/config.yaml`, such as starting a product from nothing.
---

# Create a project, then fill its starting drafts

This skill creates the project, so it has no project gate: there is no project yet for a gate to find. With the
Owner, you pick the project's packs and fill the drafts the CLI writes; then the Owner approves each one.

## 1. Create the project: list the packs, then init

Run this first, from the folder that becomes the project root, before any other command or file read:

```
specstone init --list-packs
```

It prints one `<pack> <version>` line per pack `init` can take; a home-folder pack's line ends `(personal)`. Relay
any warning it prints, such as a home-folder pack that did not load. Run no `check` and no look for `.specstone/`
before it.

Show the Owner that list and ask once which packs the project needs; `prd-core` is always pinned, so do not ask for
it. Then run `init`. The software default alone takes no `--pack`. Any other pick replaces the default: add one
`--pack <pack>` per pick, and name `software-tech` too when the project is software:

```
specstone init
```

- **0:** it printed the drafts and the config it created, with a `pinned` line for each pack a pick builds on. Go
  on, and follow the `specstone-expert-sdd` skill from here: its gate now passes, and its rules govern every write
  below.
- **64, `config_exists`:** tell the Owner this folder is already a Specstone project, and stop. The CLI changed no
  file; run nothing more.
- **78, `pack_not_found` or `pack_unreadable`:** name the pack the CLI refused, tell the Owner no file changed, and stop.
- **Any other exit:** report the CLI's error and stop.

## 2. Fill each draft with the Owner

Take the drafts one at a time, in the order `specstone init` printed them.
The goal doc holds the goals the Owner names, or none. The glossary doc, titled `# Domain glossary`, holds the terms the
Owner names, or none. For each draft:

1. Run `specstone guide <type>` for its title and sections, and `specstone guide <type> --json` for its fields.
2. Ask the Owner for the title, each section, and each field the guide describes, such as `owner` on the project doc and
   `code` on the doc that has one; or propose a value and let them correct it. Write only what they gave or agreed to. A new
   project has one code target, so no `set` here carries `--target`.
3. Read every base at once with `specstone get <type>:<name> --json`: `docs[0].bases.title`,
   `docs[0].bases.sections.<key>`, `docs[0].bases.fields.<id>`.
4. Pipe each value in through the matching call:

```
specstone set <type>:<name> --title --base <hash>
specstone set <type>:<name>#<section key> --base <hash>
specstone set <type>:<name> --field <id> --base <hash>
```

Exit 75, `base_mismatch`: read the target again and merge before you retry. Any other non-zero exit: report it and
stop.

When `init` printed a tech stack draft, its `code` field lists the folders the code will live in, relative to the
root. Fill it before you ask for approval. A listed folder that does not
exist yet draws no finding while no record entry of its code target is `implemented`, and `code_root_missing` once one
is and the folder is still missing; keep the entry either way.

## 3. Get the drafts approved

Tell the Owner the drafts are filled, then follow `../specstone-expert-sdd/references/approve.md`,
with `--no-audit`.

## 4. Features go to brainstorming

This skill writes no feature doc. A feature the Owner names during setup waits until the drafts are written;
then, and for every later feature, follow the `specstone-brainstorming-sdd` skill, one feature at a time.

## Red flags

| Thought                                          | Do instead                                                                    |
|--------------------------------------------------|-------------------------------------------------------------------------------|
| "Check for a project first, as other skills do." | Run `specstone init --list-packs` first; `init` refuses on its own.           |
| "Software plus another pack: pass only that."    | A `--pack` replaces the default: name `software-tech` too.                     |
| "Already a project: I'll migrate it."            | Say it is a project already, and stop.                                        |
| "No code yet, so the code roots can wait."       | Fill `code` before asking for approval.                                       |
| "`code_root_missing`: clear the `code` field."   | Keep it; the folder comes with the code.                                      |
| "The Owner named a feature: `specstone new`."    | Note it; the `specstone-brainstorming-sdd` skill takes it.                    |
| "I'll run `specstone approve` without an `ok`."  | Follow `../specstone-expert-sdd/references/approve.md`, with `--no-audit`. |
