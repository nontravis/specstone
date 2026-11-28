# Specstone launch campaign — design

## Intent

Plan a four-week campaign that gets developers who build with AI agents to start their next project with Specstone.
It advances PV-01 (Start with Specstone) and serves PG-01 (New GitHub stars) and PG-02 (Projects started).

## Goals

- One new top feature for the campaign, with its campaign plan as the feature's `campaign` spec doc.
- The stable marketing facts the plan links: audience, positioning, messaging, voice, content pillars, lifecycle,
  loyalty, and one channel doc per channel.
- The plan follows the `product_launch` pattern.

## Non-goals

- Writing the posts, the video script, or the README survey text; the Owner's own content work produces them later.
- A results doc; `campaign_results` comes after week 4.
- Persona docs: no research exists yet, and a persona's Vocabulary needs verbatim research words.
- Competitor docs.

## Anti-goals

- No claim, count, client, or quote about Specstone or the Owner beyond the facts PROJECT and the Owner's answers state.
- No post that breaks a community's posting rules ([NFR-DS01](gnfr:gnfr#design_standards)).
- No plan that needs more than the Owner time budget ([NFR-O01](gnfr:gnfr#operability)).
- No paid media of any kind.

## Constraints

- `project:project#out_of_scope`: no paid ads or other paid media, no conference sponsorship, no hosted version.
- `gnfr:gnfr#operability` NFR-O01: ≤ 40 hours of the Owner's time across weeks 1 to 4.
- `gnfr:gnfr#design_standards` NFR-DS01: 0 posts removed for breaking a community's rules.
- `goal:goal#short_term` PG-01 and PG-02 own the success bounds; the campaign links them and restates no number.
- PV-01 (Start with Specstone): every decision must lead a developer toward `specstone init` on a new project; none
  may trade that for reach alone.

## Approaches

- **Picked — one launch week inside four weeks:** week 1 prepares and warms up, week 2 is the launch (Show HN and
  r/ClaudeAI), week 3 reaches the Thai developer groups, week 4 follows up. One clear launch day focuses the Owner's
  40 hours and gives every post one link target.
- Lost — steady drip over four weeks: same posts spread evenly; no launch day, so the Show HN and Reddit posts compete
  with nothing to point at and the plan has no launch window to judge.
- Lost — one big-bang day: every channel on day 1; it leaves weeks 2 to 4 with no plan and gives no time to answer
  feedback before the Thai groups.

## Decisions

- D1: The campaign is one new top feature, named for the developer's outcome: "Start the next project with
  Specstone", slug `launch_campaign`, system `Launch campaign`, serving PV-01, PG-01, and PG-02, with pattern
  `product_launch`.
- D2: The primary segment is developers and indie makers who already use Claude Code, Codex, or Cursor; the wider
  audience is people building projects together with AI agents.
- D3: Channels are X, LinkedIn, Reddit (r/ClaudeAI), one Show HN post, Thai developer Facebook groups, and one
  5-minute demo video on YouTube; each gets one `channel` doc.
- D4: Channels group as owned (the Specstone GitHub README, YouTube, X, LinkedIn), earned (Show HN, r/ClaudeAI, Thai
  developer Facebook groups), and paid (none).
- D5: Price and sales model: Specstone is free and open source (BSD-3-Clause); nothing is sold, and the call to action
  is to install it and run `specstone init` on a new project.
- D6: Week plan: week 1, the README survey goes live, the demo video goes up on YouTube, and warm-up posts start on X
  and LinkedIn; week 2, the launch, with the Show HN post and the r/ClaudeAI post on its first day; week 3, the Thai
  developer Facebook groups; week 4, follow-up posts and replies.
- D7: The launch date is the first day of campaign week 2; the follow-up window is weeks 3 and 4.
- D8: Cadence: X, 3 posts a week; LinkedIn, 1 post a week; YouTube, 1 video in week 1; Show HN, 1 post in week 2;
  r/ClaudeAI, 1 post in week 2; each Thai developer Facebook group, 1 post in week 3. The campaign posts in at most 3
  Thai developer Facebook groups; the Owner picks them before week 3, only groups whose rules allow a project post.
- D9: Metrics: acquisition is new GitHub stars (PG-01) and activation is projects started with `specstone init`
  (PG-02), counted from the README survey; per channel, the views, reactions, and comments each platform shows on
  the campaign's posts.
- D10: After `specstone init`: the README and the demo video take a new user to first use; the Owner answers every
  campaign comment and GitHub issue during the four weeks; a user who finished a first project is asked to star the
  repository and share it.
- D11: Core message: "Specs carved in stone outlast the code." Pillars, each proven by a mechanism: agents read only
  the docs a task needs (`specstone context`); every break is listed (`specstone check`); docs change only when the
  owner runs `specstone approve`; packs shape the spec per industry, and skills install for Claude Code, Codex, and
  Cursor.
- D12: Posts to the Thai developer Facebook groups are written in Thai; every other channel is in English. The
  messages stay the same in both.
- D13: Voice: plain, direct, developer to developer; show commands and real output; no hype words and no number the
  docs do not hold. The tone shifts with the reader: a reader new to Specstone gets the why first, in one line; a
  reader trying it gets commands and output; a reader with a problem gets a direct answer and a fix or an issue link.
- D14: Content pillars: why specs outlast code; how Specstone works, shown through `context`, `check`, and
  `approve`; Specstone beyond code, such as this campaign planned with the `marketing` pack.
- D15: Positioning: alternatives are agent instruction files and loose markdown notes, an issue tracker, or no spec
  at all; the market category is spec-driven development for AI coding agents.
- D16: Lifecycle stages: aware, tried (installed), started (ran `specstone init` on a new project), active (keeps its
  docs with `check` and `approve`), advocate (stars or shares); a started user becomes active at their first
  `specstone approve` on the new project; loyalty keeps users through the D10 replies, and offers no paid reward.
- D18: Channel audiences: X, Reddit, Show HN, and YouTube reach the primary segment; LinkedIn reaches the primary
  segment and the wider audience; the Thai developer Facebook groups reach Thai-speaking developers in the primary
  segment.
- D17 (plan): Write the docs in English.

## Reach

- `project:project`
- `goal:goal`
- `gnfr:gnfr`
- `features:features`
- New docs: the feature `launch_campaign`, its `campaign` doc, the singular `audience`, `positioning`, `messaging`,
  `voice`, `content_pillars`, `lifecycle`, and `loyalty` docs, and six `channel` docs: `x`, `linkedin`, `reddit`,
  `show_hn`, `thai_facebook_groups`, `youtube`.

## Left to the builder

- The wording of each post, the video script, and the README survey question.
- The order of posts within a week.

## Open questions

None.

## Calls made

- Builder check `sdd-auditor.audit.b7x2m5.md`: the four `Fix:` findings (positioning value and unique attributes,
  messaging pillar heading, feature flow star step) are answered by the facts and D10, D11; they enter the fix loop.
- The Owner keeps D10's reply to every campaign comment and GitHub issue, inside NFR-O01's 40 hours.
- The Owner keeps the writer's hype-word examples in the voice doc.
- Per-channel measures stay "what each platform shows" (D9); a platform with no view count simply logs none.
- The campaign doc sets no `covers` field until the content folder exists.

## Owner answers after the builder check

- Thai groups: at most 3, picked by the Owner before week 3, only groups whose rules allow a project post (D8).
- Channel audiences: D18.
- Started to active: the first `specstone approve` on the new project (D16).
- Tone shift: D13.
