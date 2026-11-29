# Example: marketing campaign

A four-week launch campaign for Specstone itself, written as a PRD and a marketing spec with Specstone.

These docs plan a campaign; they are not Specstone's product docs. The goals, channels, and budget in them are
example values, not real targets.

## The brief

> A four-week campaign that gets developers who build with AI agents to start their next project with Specstone.

An agent played Nonthawit, Specstone's creator, from a one-page brief. The brief marked each line as a fact (what
Specstone is and does) or an example value (audience segment, channels, budget, targets). The agent answered its own
brainstorm questions and approved the drafts under `auto`. No human approved these docs.

## How it was made

1. In an empty folder, one headless Claude Code session got this prompt:

   ```text
   You are building a public Specstone example. Read persona.md first: you play Nonthawit, the owner of this project.

   1. Set up this empty folder as a Specstone project with the specstone-init skill. Use the packs prd-core and
      marketing.
   2. Brainstorm the Specstone launch campaign with the specstone-brainstorming-sdd skill and take it to approved
      drafts. Whenever a skill would ask the owner a question or wait for the owner, answer it yourself as Nonthawit, from
      persona.md, and keep going. Never stop to wait for a human.
   3. Approve the drafts with `specstone approve --auto` once they are clean.
   4. Finish when `specstone check` reports no finding other than agent-file findings. End with one line listing the
      approved doc paths.

   Write every doc in English.
   Treat only the lines marked (fact) in persona.md as facts about a real person or product; never invent an achievement, count, client, or quote.
   ```

2. The session wrote one feature, a campaign plan, and a doc for each of six channels: X, LinkedIn, Reddit, Show HN,
   Thai developer Facebook groups, and YouTube. It passed `specstone check` with no finding and approved.
3. A second session started cold and grounded itself for the week-one posts of the feature `launch_campaign` with
   the `specstone-read-sdd` skill.

The Specstone project sits in [project/](project/). It holds the agent files `specstone migrate` writes, and
`specstone check` there reports no finding; CI fails when check finds anything or `migrate --dry-run` plans work.

## Open these first

| File | Why |
|---|---|
| [PROJECT.md](project/docs/prds/PROJECT.md) | the vision and scope the campaign serves |
| [GOAL.md](project/docs/prds/GOAL.md) | the two goals and how each is measured |
| [CAMPAIGN.md](project/docs/specs/f01_launch_campaign/CAMPAIGN.md) | the week-by-week plan |
| [POSITIONING.md](project/docs/specs/marketing/POSITIONING.md) | who Specstone is for and what it replaces |
| [Channels](project/docs/specs/marketing/channels/) | one doc per channel, with its format and rules |

## What the agent got

Grounding took 6 tool calls: load the skill, read one of its reference pages, run `specstone structure` to find the
feature's docs, run `specstone context launch_campaign --for implement --out`, and read the two files it saved. The
second file already holds the voice, pillar, messaging, and channel docs the posts follow, in full, so the agent
needed no second `specstone context` call. The context file is [context/launch_campaign.implement.md](context/launch_campaign.implement.md): 5.0 KB, against
15.3 KB for every PRD and spec doc in the project.

From that the agent listed what week one must ship (the README survey, the demo video, warm-up posts on X and
LinkedIn), the call to action, the voice and messaging docs every post follows, the audience, the rule that no post
may be removed by a moderator, and the 40-hour, no-paid-media limit, each with its source doc.
