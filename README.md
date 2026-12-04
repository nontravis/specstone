<img src=".github/assets/banner.png" alt="Specstone" width="100%">

**English** · [ภาษาไทย](readme/README-th.md)

[![Release](https://img.shields.io/github/v/release/nontravis/specstone)](https://github.com/nontravis/specstone/releases)
[![CI](https://github.com/nontravis/specstone/actions/workflows/ci.yaml/badge.svg?branch=develop)](https://github.com/nontravis/specstone/actions/workflows/ci.yaml)
[![License](https://img.shields.io/github/license/nontravis/specstone)](LICENSE)

<p align="center"><img src="readme/assets/badge.png" alt="" width="96"></p>

<h1 align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="readme/assets/slogan-dark.png">
    <img src="readme/assets/slogan-light.png" alt="Specs carved in stone outlast the code." width="632">
  </picture>
</h1>

Specstone keeps your project's PRD and spec as plain markdown in git. Docs change only when the owner approves, and
every AI agent you use builds on them.

<img src="readme/assets/c-dataflow.png" alt="Your idea and your plugins feed Specstone's PRD and spec; agents, plan and build tools, and a shareable HTML copy read from it." width="100%">

## Why

AI agents write code fast. They also guess when the plan lives in someone's head or in scattered notes.

| The problem | What Specstone does |
|---|---|
| An agent has no single source for what to build, so it guesses. | One PRD and one spec tree per project, in a fixed shape the agent can rely on. |
| An agent re-reads whole files to find one rule, and still misses some. | `specstone context` hands the agent a task's docs and the sections they link to, in one call. In the examples that file is 14% to 33% the size of the project's docs. |
| Docs drift from the code and from each other. | `specstone check` lists every break in one run, and the sync skill brings docs back in line after code changes. |
| Every industry needs a different spec. | The PRD shape is shared; the spec shape comes from a pack you pick per project: software, design system, marketing, personal branding, or your own. |
| A doc changes and nobody notices. | Agents write drafts. Nothing becomes the plan until the owner runs `specstone approve`. |

## Quickstart

1. Install the CLI (macOS or Linux; Windows is under [Install, update, uninstall](#install-update-uninstall)):

   ```sh
   curl -fsSL https://raw.githubusercontent.com/nontravis/specstone/main/install.sh | sh
   ```

2. Open an empty folder for your project, kept in git so every approved change has history, and run:

   ```sh
   specstone init
   ```

   It writes the starting drafts, the project config, and the skills for your agents. The project starts on the
   `prd-core` and `software-tech` packs. To start on other packs, run `specstone init --pack marketing` instead
   (`specstone init --list-packs` shows them all); to change them later, use `specstone migrate --add <pack>` or
   `--remove <pack>`.

3. Open Claude Code in the folder (Codex and Cursor get the same skills) and ask it:

   > Brainstorm the first feature of my project with the specstone-brainstorming-sdd skill: <your idea in one sentence>

4. Read the drafts the agent wrote, then approve them:

   ```sh
   specstone approve
   ```

You now have an approved PRD and spec that every later task starts from.

## How it works

<img src="readme/assets/b-loop.png" alt="Brainstorm, draft, check, approve, plan, build, and sync circle the PRD and spec docs." width="100%">

| Step | Who | How |
|---|---|---|
| Brainstorm | agent and owner | the [`specstone-brainstorming-sdd`](packages/specstone_core/assets/agent/specstone-brainstorming-sdd/SKILL.md) skill asks what you want and why |
| Draft | agent | writes docs only through `specstone new` and `specstone set`, so every write is checked |
| Check | agent | `specstone check` must report nothing before review |
| Approve | owner | `specstone approve` shows each draft; nothing is final without it |
| Plan | agent | the [`specstone-plan-sdd`](packages/specstone_core/assets/agent/specstone-plan-sdd/SKILL.md) skill plans from the approved docs |
| Build | agent | reads the docs a task needs with `specstone context <story> --for implement` |
| Sync | agent | the [`specstone-sync-sdd`](packages/specstone_core/assets/agent/specstone-sync-sdd/SKILL.md) skill updates the spec after the code changes |

## Examples

Each example is a real run. An agent played the owner from a one-page brief, went through the flow above, and approved
under `auto`; targets and budgets in the briefs are example values. CI runs `specstone check` on every example.

| Example | Packs | Shows | What the agent got |
|---|---|---|---|
| [Todo app](examples/todo-app/): a web app with its own design system | `prd-core`, `software-tech`, `software-design-system` | the plan for one story | 17.7 KB of 76.2 KB, in 4 tool calls |
| [Personal branding](examples/personal-branding/): Nonthawit's brand | `prd-core`, `marketing`, `personal-branding` | one story's rules | 6.4 KB of 45.5 KB, in 3 tool calls |
| [Marketing campaign](examples/marketing-campaign/): Specstone's own launch | `prd-core`, `marketing` | the campaign plan | 5.0 KB of 15.3 KB, in 6 tool calls |

"What the agent got" is the size of the `specstone context` file against every PRD and spec doc in the project, and
the tool calls a fresh agent spent to ground itself, loading the skill included. Each example README has the prompts
and the full count.

## Configuration

Set these in `.specstone/config.yaml`, except the environment variable. Every setting is optional unless the table says
otherwise.

| Setting | Where | Default | What it does |
|---|---|---|---|
| `SPECSTONE_APPROVE_MODE` | environment variable | `ask` | `auto` lets `specstone approve --auto` approve the drafts that pass every clean-draft test. Under `ask`, or any other value, that command approves nothing and hands every draft to you. |
| `packs:` | config | `prd-core` required | Maps each pack the project uses to its pinned version, `MAJOR.MINOR.PATCH`. A pack not listed is not loaded. |
| `code_root:` or `targets:` | config | `code_root: .` | The folder, relative to the project root, that code pointers resolve from. `targets:` gives each named target its own `code_root:`; use it in place of `code_root:`, never beside it. |
| `verification_coverage:` | config | off | `fr` (or `true`) or `edge_case` turns on the Verification matrix checks. It needs a doc type with a `verification_matrix` section. |
| `number_label_prefixes:` | config | none | Your own number label prefixes, such as `[FO-, CO-]`, for `check` to find cited in place of a link. |
| `cleanup.*` | config | 24 hours, 256 MB, 7 days | `bundles_max_age_hours` and `bundles_max_mb` bound the saved bundles; `reports_max_age_days` bounds the saved reports. Each takes a positive integer. |
| `check.mermaid_parse_timeout_seconds` | config | `10` | Seconds one Node run may take to parse Mermaid diagrams. Past it, `check` reports `diagram_parse_timed_out` on each block left unanswered. |

## Concepts

<img src="readme/assets/a-layers.png" alt="People, skills, the CLI, and the core sit above the PRD and spec docs, which a pack shapes." width="100%">

- **PRD**: what to build and why. Vision, goals, features, user stories, requirements. Every project uses the same
  shape from the `prd-core` pack, whatever its industry.
- **Spec**: how to build it. Its doc types come from the packs the project picks, such as a tech stack and API docs
  for software, or positioning and channels for marketing.
- **Pack**: a versioned set of doc types and the rules each one follows. `specstone migrate` moves a project to a new
  pack version and keeps its history. Ask your agent to use the [`specstone-migrate`](packages/specstone_core/assets/agent/specstone-migrate/SKILL.md) skill to run it.
- **Pattern**: a checklist a pack ships for a common kind of feature, such as [`crud`](packages/specstone_core/packs/software-tech/patterns/crud.yaml), [`auth`](packages/specstone_core/packs/software-tech/patterns/auth.yaml), or [`payment`](packages/specstone_core/packs/software-tech/patterns/payment.yaml) in
  `software-tech`, or [`product_launch`](packages/specstone_core/packs/marketing/patterns/product_launch.yaml) in `marketing`. A feature lists the patterns it follows, so its stories cover
  each item or its out-of-scope names the item it skips; `check` flags a pattern or item that does not exist. List
  them with `specstone guide --pattern`, or browse the [software-tech](packages/specstone_core/packs/software-tech/patterns/) and [marketing](packages/specstone_core/packs/marketing/patterns/) patterns.
- **Draft and approve**: agents write drafts; the owner approves. Approved docs are the plan.
- **Owner**: the person who owns the docs and approves every change.

## Custom packs

Shipped packs. `specstone init` pins `prd-core` and `software-tech`, `specstone init --pack <pack>` pins the ones you
name, and `specstone migrate --add <pack>` adds one later:

| Pack | For |
|---|---|
| [`prd-core`](packages/specstone_core/packs/prd-core/) | the PRD every project shares |
| [`software-tech`](packages/specstone_core/packs/software-tech/) | software: tech stack, architecture, API, security, decisions |
| [`software-design-system`](packages/specstone_core/packs/software-design-system/) | a project's own design system: tokens, components, guidelines |
| [`marketing`](packages/specstone_core/packs/marketing/) | positioning, audience, messaging, channels, campaigns |
| [`personal-branding`](packages/specstone_core/packs/personal-branding/) | a person's brand on top of `marketing`: story, offer, proof, voice |
| [`agent-skills`](packages/specstone_core/packs/agent-skills/) | projects that build agent skills and agents |

After you install a new Specstone release, ask your agent to use the [`specstone-migrate`](packages/specstone_core/assets/agent/specstone-migrate/SKILL.md) skill to bring the project up to it.

Your industry needs a doc type no pack has? Ask your agent to use the [`specstone-customize-doc-types`](packages/specstone_core/assets/agent/specstone-customize-doc-types/SKILL.md) skill. A project
stores only its changes on top of a shipped pack, so upgrades keep working. Personal packs live in
`~/.specstone/packs`. To share a pack or ship it with Specstone, see [Packs](CONTRIBUTING.md#packs) in
CONTRIBUTING.

## Works with your agents and plugins

`specstone init` writes the same skills for Claude Code (`.claude/`), Codex (`.agents/`, `.codex/`), and Cursor
(`.cursor/`).

| Skill | Use it to |
|---|---|
| [`specstone-init`](packages/specstone_core/assets/agent/specstone-init/SKILL.md) | start a project from an empty folder |
| [`specstone-brainstorming-sdd`](packages/specstone_core/assets/agent/specstone-brainstorming-sdd/SKILL.md) | add or reshape a feature, from idea to approved drafts |
| [`specstone-update-sdd`](packages/specstone_core/assets/agent/specstone-update-sdd/SKILL.md) | change one value or passage in an existing doc |
| [`specstone-expert-sdd`](packages/specstone_core/assets/agent/specstone-expert-sdd/SKILL.md) | write or confirm a doc in its template's shape |
| [`specstone-read-sdd`](packages/specstone_core/assets/agent/specstone-read-sdd/SKILL.md) | give a task the docs it needs |
| [`specstone-plan-sdd`](packages/specstone_core/assets/agent/specstone-plan-sdd/SKILL.md) | plan approved docs |
| [`specstone-sync-sdd`](packages/specstone_core/assets/agent/specstone-sync-sdd/SKILL.md) | bring the spec in line after code changes |
| [`specstone-customize-doc-types`](packages/specstone_core/assets/agent/specstone-customize-doc-types/SKILL.md) | add or change doc types for your project |
| [`specstone-migrate`](packages/specstone_core/assets/agent/specstone-migrate/SKILL.md) | move a project to the installed CLI's version, then fill what the check lists |
| [`specstone-bootstrap-prd`](packages/specstone_core/assets/agent/specstone-bootstrap-prd/SKILL.md) | bring PRD docs up to a new pack version |
| [`specstone-bootstrap-spec`](packages/specstone_core/assets/agent/specstone-bootstrap-spec/SKILL.md) | bring spec docs up to a new pack version |

Specstone owns the PRD and spec. It does not replace your brainstorming, planning, or coding plugins: they can hand
ideas in, and read the docs back out with `specstone context`.

### Optional plugins

Specstone needs no other plugin. These fit beside it because each one writes or reads markdown: hand their output to
`specstone-brainstorming-sdd`, and let them read the approved docs back with `specstone context`.

| Plugin | Brings in | Takes out |
|---|---|---|
| [superpowers](https://github.com/obra/superpowers) | a brainstorm or design doc | plans and code built from `specstone context` |
| [BMAD Method](https://github.com/bmad-code-org/bmad-method) | a brief, PRD, or architecture its agents wrote | stories its agents build from the approved docs |
| [AI Hero skills](https://github.com/mattpocock/skills) | a spec from `/grill-with-docs` or `/to-spec` | tickets and code from `/to-tickets` and `/implement` |
| [Spec Kit](https://github.com/github/spec-kit) | per-feature specs to take into one project spec | — |
| [Kiro](https://kiro.dev/docs/specs) | `requirements.md` and `design.md` to take into the PRD and spec | — |

None of these is tested end to end with Specstone yet; open an issue if a hand-off breaks.

## CLI

Type `stn` instead of `specstone` when no other tool on your PATH uses that name.

| Group | Commands |
|---|---|
| Set up | `init`, `migrate`, `upgrade` |
| Read | `context`, `get`, `list`, `search`, `structure`, `refs`, `guide` |
| Write (as drafts) | `new`, `set`, `rename`, `reorder`, `move`, `delete` |
| Approve | `approve` |
| Check | `check` |
| Render | `format`, `build` |

Run `specstone <command> --help` for each command's options.

## Install, update, uninstall

On macOS or Linux:

```sh
curl -fsSL https://raw.githubusercontent.com/nontravis/specstone/main/install.sh | sh
```

On Windows, in PowerShell:

```powershell
irm https://raw.githubusercontent.com/nontravis/specstone/main/install.ps1 | iex
```

The script installs the CLI in `~/.specstone/bin` and adds that folder to your PATH.

To upgrade, run `specstone upgrade`. It replaces the CLI and, in a project that needs it, prints the command that
fixes the project.

To uninstall:

```sh
curl -fsSL https://raw.githubusercontent.com/nontravis/specstone/main/uninstall.sh | sh
```

```powershell
irm https://raw.githubusercontent.com/nontravis/specstone/main/uninstall.ps1 | iex
```

Uninstalling keeps your personal packs in `~/.specstone/packs`.

## FAQ

**How is this different from Spec Kit, Kiro, or BMAD?**
[Spec Kit](https://github.com/github/spec-kit) and [Kiro](https://kiro.dev/docs/specs) write a spec per feature
(requirements, design, tasks) and drive it to code. [BMAD](https://github.com/bmad-code-org/bmad-method) runs agent
roles such as analyst, product manager, and architect that write a brief, a PRD, and an architecture. Specstone keeps
one PRD and spec for the whole project, in a shape a pack defines for your industry, checks every doc against every
other, and changes nothing without the owner's approval.

**Is it only for software?**
No. The PRD shape is the same for any project. The examples include a personal brand and a marketing campaign.

**Where do my docs live?**
In your repository, as markdown under `docs/`. Specstone keeps a local index next to them that git ignores.

## Status and roadmap

- [x] Set up a project and upgrade its packs (`init`, `migrate`, `upgrade`)
- [x] Read the docs a task needs (`context`, `get`, `search`, and the rest)
- [x] Write docs as drafts, and approve them (`new`, `set`, `move`, `approve`)
- [x] Check every doc against every other (`check`)
- [x] Format docs and build a shareable HTML copy (`format`, `build`)
- [x] Skills for Claude Code, Codex, and Cursor
- [x] Shipped packs for software, design systems, marketing, personal branding, and agent skills
- [ ] MCP server, for agents without a shell

## Contributing and license

See [CONTRIBUTING.md](CONTRIBUTING.md) to build and test Specstone. Licensed under [BSD-3-Clause](LICENSE).
