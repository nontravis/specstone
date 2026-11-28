<!-- Saved output of `specstone context launch_campaign --for implement --out` (bundle file), 2.2.0-dev.0, 2026-11-28 -->

==> launch_campaign (feature) · prds/features/f01_launch_campaign/FEATURE.md <==
---
approved: "2c6d6b3ebc38"
summary: Brings Developers who build with AI agents to start their next project with Specstone.
vision:
  - PV-01
goals:
  - PG-01
  - PG-02
system: Launch campaign
patterns:
  - product_launch
---


# Start the next project with Specstone

## Problem {#problem}

A Developer builds a project with Claude Code, Codex, or Cursor. As the agent changes the code, what the product should do drifts. Nothing in the repository says which behavior is right.

## Benefit hypothesis {#benefit_hypothesis}

We believe more Developers will start new projects with Specstone if Developers attain a spec that outlasts the code with the launch campaign.

## Success measures {#success_measures}

- Developers star the Specstone repository on GitHub — the target and date of [PG-01](../../GOAL.md#pg-01--new-github-stars)
- Developers start new projects with `specstone init` — the target and date of [PG-02](../../GOAL.md#pg-02--projects-started)

## Current alternatives {#current_alternatives}

- The competitive alternatives of [Positioning](../../../specs/marketing/POSITIONING.md#competitive-alternatives) — the campaign shows Developers a spec that outlasts the code, on a new project of their own

## Feature flow {#flow}

```mermaid
flowchart LR
  Post["Campaign post or demo video"] --> Readme["Specstone GitHub README"]
  Readme --> Install["Install Specstone"]
  Install --> Init["Run specstone init on a new project"]
  Init --> Survey["Answer the README survey"]
  Init --> First["Finish a first project"]
  First --> Star["Star and share the repository"]
```

## Out-of-scope {#out_of_scope}

- The wording of each post, the video script, and the README survey question — not planned; the Owner writes them outside the docs
- Paid ads and any other paid media — not planned, per [Out-of-scope](../../PROJECT.md#out-of-scope)
- A campaign results doc — not planned before the end of campaign week 4
- Persona docs — not planned until persona research exists
- Competitor docs — not planned

## Appetite {#appetite}

The Owner time budget of [NFR-O01](../../GNFR.md#nfr-o01--owner-time-budget) sets the appetite.

==> launch_campaign (campaign) · specs/f01_launch_campaign/CAMPAIGN.md <==
---
approved: "502607ffa483"
---


# Specstone launch campaign

## Plan {#plan}

- **Objective:** Developers who build with AI agents start their next project with Specstone, per [PV-01](../../prds/PROJECT.md#pv-01--start-with-specstone).
  - The goals are [PG-01](../../prds/GOAL.md#pg-01--new-github-stars) and [PG-02](../../prds/GOAL.md#pg-02--projects-started).
- **Audience:** the segments of [Segments](../marketing/AUDIENCE.md#segments).
- **Key messages:** the core message and pillars of [Messaging](../marketing/MESSAGING.md), against the [Positioning](../marketing/POSITIONING.md).
  - Every post speaks in the [Voice](../marketing/VOICE.md) and draws on a theme of [Content pillars](../marketing/CONTENT_PILLARS.md).
- **Price and sales model:** Specstone is free and open source, per [Specstone](../../prds/GLOSSARY.md#terms); nothing is sold.
  - The call to action is to install Specstone and run `specstone init` on a new project.
- **Channels:**
  - Owned: the Specstone GitHub README, [YouTube](../marketing/channels/youtube.md), [X](../marketing/channels/x.md), and [LinkedIn](../marketing/channels/linkedin.md).
  - Earned: [Show HN](../marketing/channels/show_hn.md), [Reddit](../marketing/channels/reddit.md), and the [Thai developer Facebook groups](../marketing/channels/thai_facebook_groups.md).
  - Paid: none, per [Out-of-scope](../../prds/PROJECT.md#out-of-scope).
- **Week 1:** the README survey goes live, the demo video goes up on YouTube, and warm-up posts start on X and LinkedIn.
- **Week 2:** the launch, with the Show HN post and the r/ClaudeAI post on its first day.
- **Week 3:** the posts in the Thai developer Facebook groups.
- **Week 4:** follow-up posts and replies.
- **Launch window:** the launch date is the first day of campaign week 2; the follow-up window is campaign weeks 3 and 4.
- **Success metrics:**
  - Acquisition: new GitHub stars, per [New GitHub stars](../../measurements/new_github_stars/MEASUREMENT.md).
  - Activation: projects started with `specstone init`, per [Projects started](../../measurements/projects_started/MEASUREMENT.md).
  - Per channel: the Measures section of each channel doc.
- **After `specstone init`:** a new user moves on by the [Triggers](../marketing/LIFECYCLE.md#triggers) and stays by the [Retention](../marketing/LOYALTY.md#retention).
- **Bounds:**
  - Every post keeps [NFR-DS01](../../prds/GNFR.md#nfr-ds01--community-posting-rules).
  - The whole plan fits [NFR-O01](../../prds/GNFR.md#nfr-o01--owner-time-budget).

==> names: launch_campaign (feature) <==
- launch_campaign (campaign) · 625 tokens
==> bundle: 2 docs, 1245 tokens <==
- launch_campaign (feature)
- launch_campaign (campaign)
