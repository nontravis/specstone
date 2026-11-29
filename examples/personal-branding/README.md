# Example: personal branding

Nonthawit's personal brand, written as a PRD and a marketing spec with Specstone. The personal-branding pack builds
on the marketing pack.

## The brief

> Build Nonthawit's personal brand so developers who build with AI coding agents know him for spec-driven
> development.

An agent played Nonthawit, Specstone's creator, from a one-page brief. The brief marked each line as a fact (he is a
Thai solo builder who created Specstone) or an example value (audience, offer, channels, 12-month targets). The agent
claimed nothing beyond the facts, answered its own brainstorm questions, and approved the drafts under `auto`. No human
approved these docs, and the targets in them are examples.

## How it was made

1. In an empty folder, one headless Claude Code session got this prompt:

   ```text
   You are building a public Specstone example. Read persona.md first: you play Nonthawit, the owner of this project.

   1. Set up this empty folder as a Specstone project with the specstone-init skill. Use the packs prd-core, marketing,
      and personal-branding.
   2. Brainstorm Nonthawit's personal brand with the specstone-brainstorming-sdd skill and take it to approved drafts.
      Whenever a skill would ask the owner a question or wait for the owner, answer it yourself as Nonthawit, from persona.md,
      and keep going. Never stop to wait for a human.
   3. Approve the drafts with `specstone approve --auto` once they are clean.
   4. Finish when `specstone check` reports no finding other than agent-file findings. End with one line listing the
      approved doc paths.

   Write every doc in English.
   Treat only the lines marked (fact) in persona.md as facts about a real person or product; never invent an achievement, count, client, or quote.
   ```

2. The session wrote four features (real-run posts, a monthly blog walkthrough, meetup talks, a team workshop) with
   six user stories, plus the brand's story, offer, proof, and voice. It passed `specstone check` with no finding and
   approved.
3. A second session started cold and grounded itself for one story, `real_run_posts/follow_real_run`, with the
   `specstone-read-sdd` skill.

The Specstone project sits in [project/](project/). It holds the agent files `specstone migrate` writes, and
`specstone check` there reports no finding; CI fails when check finds anything or `migrate --dry-run` plans work.

## Open these first

| File | Why |
|---|---|
| [PROJECT.md](project/docs/prds/PROJECT.md) | the vision and scope everything else serves |
| [FEATURES.md](project/docs/prds/FEATURES.md) | the four features and the goals they serve |
| [Follow a real run](project/docs/prds/features/f01_real_run_posts/us01_follow_real_run/USER_STORY.md) | one story, with its rules and scenarios |
| [PROOF.md](project/docs/specs/marketing/PROOF.md) | the only credential the brand claims |
| [VOICE.md](project/docs/specs/marketing/VOICE.md) | how every post sounds |

## What the agent got

Grounding took 4 tool calls: load the skill, run
`specstone context real_run_posts/follow_real_run --for implement --out`, read the file it saved, and read its
reference list by its read plan. The context file is [context/follow_real_run.implement.md](context/follow_real_run.implement.md):
6.4 KB, against 45.5 KB for every PRD and spec doc in the project.

From that the agent listed what the week's posts must hold (one English and one Thai post of the same run, on X and
LinkedIn, with at least one unedited command and its output), how to handle a failed run, the rule that every claim
about Specstone links to the repository or a release, and what the feature leaves to the blog, each with its source
doc.
