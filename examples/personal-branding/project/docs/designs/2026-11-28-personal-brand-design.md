# Personal brand: foundation and first features — change note

## Intent

Give Nonthawit's personal brand its foundation specs and its first PRD features, so developers who build with AI
coding agents know him for spec-driven development. Advances PV-01 (project:project#vision).

## Goals

- Write every singular marketing and personal-branding spec the packs require: audience, positioning, voice,
  messaging, offer, proof, story, content pillars, lifecycle, loyalty, and relationships.
- Write the three personas the audience segments link, and one channel doc per channel.
- Add one PRD feature per way the brand reaches its goals: weekly real-run posts and a monthly blog walkthrough for
  PG-01, meetup talks for PG-02, and the team workshop for PG-03 (goal:goal#long_term).

## Non-goals

- No campaign, campaign_results, competitor, journey, or anti_persona doc in this change.
- No post, blog draft, talk deck, or workshop material: the brand's own content work writes those outside the docs.
- No price figure for the workshop in any doc.

## Anti-goals

- Invent no achievement, count, client, quote, testimonial, talk, credential, URL, or backstory about Nonthawit or
  Specstone. The only facts are: Nonthawit is a Thai solo builder; he created Specstone, an open-source
  (BSD-3-Clause) CLI written in Dart that keeps a project's PRD and spec as markdown in git for AI agents to build on;
  the Specstone repository and its releases are his proof.
- No hype wording in any doc.
- No paid ads, paid course, or podcast (project:project#out_of_scope).

## Constraints

- gnfr:gnfr#performance NFR-P01: every workshop or talk inquiry gets a reply within 2 business days; stories and FRs
  cite it, never restate it.
- gnfr:gnfr#safety NFR-Sa01: every published claim about Specstone links a repository page or release that backs it;
  stories and FRs cite it, never restate it.
- goal:goal#long_term PG-01, PG-02, PG-03: each feature's `goals:` names the one goal it serves.
- glossary:glossary#terms: Workshop, AI coding agent, Specstone, and Spec-driven development keep their definitions,
  and Real run widens to a live or recorded session (C3); docs use these words.
- project:project#roles: stories name only Owner, Developer, Team lead, or Meetup organizer.
- PV-01: every decision keeps the brand on practical spec-driven development with AI coding agents, shown through real
  runs; a doc that drifts to general AI news or theory breaks it.

## Approaches

- **Picked — foundation plus four lean features.** The required specs, three personas, four channels, and one feature
  per goal path, each with one or two stories. Every goal has a feature that moves it, and each feature stays small.
- **Lost — foundation plus one feature.** Fewer docs, but PG-02 and PG-03 would have no feature that moves them.
- **Lost — one feature per channel.** It splits the same real-run behavior across X, LinkedIn, and the blog, and still
  leaves talks and the workshop without a home.

## Decisions

### Audience and personas

- D1: specs `audience` holds three segments, each linking its persona and restating none of it: developers and indie
  makers in Thailand and Southeast Asia who already use Claude Code, Codex, or Cursor (persona `agent_builder`); dev
  team leads whose team is adopting AI coding agents (persona `team_lead`); developer meetup organizers in Thailand
  and Southeast Asia (persona `meetup_organizer`).
- D2: three personas, each `basis: proto`, written as Nonthawit's beliefs to test, never as research:
  - `agent_builder`, "Agent-building developer", `role: Developer`, `priority: primary` (the social posts and blog
    surface). Builds daily with Claude Code, Codex, or Cursor; the agent drifts from intent once a session ends or the
    context resets; wants to see a method work on a real project before adopting it.
  - `team_lead`, "Team lead adopting AI agents", `role: Team lead`, `priority: primary` (the workshop surface). Leads
    a dev team whose members use different AI coding agents; needs one shared written spec the whole team and every
    agent reads; books training when the team's agent output stops matching what the team agreed.
  - `meetup_organizer`, "Developer meetup organizer", `role: Meetup organizer`, `priority: primary` (the meetup talk
    surface). Fills a speaker slot each event; wants a talk with a live demo that the audience can repeat.
- D3: each persona's Vocabulary holds no quote, since no research has run; its one item says no verbatim words are
  recorded yet and names where they will come from (replies to posts, inquiries). Its Sources section lists the
  beliefs above as assumptions to test.

### Positioning, messaging, voice

- D4: specs `positioning`:
  - Competitive alternatives: prompting the agent from chat with no written spec; a hand-kept instructions file or
    notes that the agent may skip; AI coding content that teaches theory or prompt tips with no real run.
  - Unique attributes: every post shows a real run, the command and its result; Nonthawit created Specstone, the
    open-source CLI the runs use; posts come in English and Thai for Thailand and Southeast Asia.
  - Value: a reader can repeat the run on their own project; the method comes from the person who built the tool; a
    Thai or Southeast Asian reader gets it in their language.
  - Best fit customers: the `agent_builder` and `team_lead` segments.
  - Market category: practical spec-driven development for AI coding agents.
- D5: specs `messaging`:
  - Core message: keep the PRD and spec as markdown in git, and the AI coding agent builds from them; every post shows
    the run.
  - Pillars, each with its proof: specs live in git, not in chat (proof: Specstone's mechanism, in the repository);
    shown through real runs (proof: each post's command and output); open source (proof: the BSD-3-Clause license in
    the repository).
  - Per audience: developers get the commands and results; team leads get how one spec serves a team on Claude Code,
    Codex, and Cursor; meetup organizers get a talk built around a live run.
- D6: specs `voice`:
  - Tone: plain, practical, shows the command and the result, no hype; calm and step by step for a stuck reader,
    brief for a reader who already runs Specstone.
  - Words to use: spec, PRD, run, command, result, draft, approve. Words to avoid: revolutionary, game-changer, 10x,
    magic, effortless, "AI will replace developers".
  - Writing habits: opens with the problem or the command; shows the command and its real output; closes with one
    next step and a link to the repository or the release used; never claims a credential, count, client, quote, or
    talk beyond the Specstone repository and its releases.

### Offer, proof, story

- D7: specs `offer` ladder, free to premium: (1) the X and LinkedIn posts and the monthly blog post, free, for
  developers, leading to trying Specstone; (2) Specstone itself, free and open source, for developers and teams,
  leading to the workshop for a team; (3) the half-day workshop, quoted per booking, for a dev team adopting AI coding
  agents, leading to the team running Specstone on its own project. The ladder states no price.
- D8: specs `proof` holds Credentials only: Nonthawit created Specstone, an open-source (BSD-3-Clause) CLI written in
  Dart; the Specstone repository and its releases back it. Results and Testimonials stay out until a real one exists
  with its source.
- D9: specs `story`:
  - Story: Nonthawit is a Thai solo builder; he created Specstone so AI agents build from a PRD and spec kept as
    markdown in git; he now shows spec-driven development through real runs. It states nothing more about his past.
  - Values: practice over theory; show the command and the result; no hype; the spec lives in git, where the team and
    the agent both read it.

### Content, lifecycle, loyalty, relationships

- D10: specs `content_pillars` themes, each with its need: real runs (see it work before adopting); writing specs an
  agent builds from (know what to write); one spec across Claude Code, Codex, and Cursor (teams on mixed tools);
  Specstone releases (what changed and how to use it).
- D11: specs `lifecycle` stages, in order: Aware (sees a post), Engaged (reads the blog or the repository), Trying (runs
  Specstone on their own project), Adopting (their team books the workshop), Advocate (shares their own run or invites
  a talk). Triggers: a post's link to the blog or repository; the blog's step-by-step run; a first run that works; a
  team need that prompts a workshop inquiry; a workshop or run worth sharing.
- D12: specs `loyalty`: Retention: the monthly blog post and one real-run post per Specstone release bring readers
  back. Rewards: a Developer who shares their own Specstone run gets a repost with credit on X or LinkedIn.
- D13: specs `relationships`, naming no real person or group: People: developer meetup organizers in Thailand and
  Southeast Asia, since each tie can lead to a talk (PG-02); team leads who reply to posts, since each tie can lead to
  a workshop inquiry (PG-03). Groups: developer meetups in Thailand and Southeast Asia that host AI coding talks,
  offered a real-run talk; developers who open issues on the Specstone GitHub repository, offered answers and
  releases. It claims no existing community and no Discussions board (Owner answer A1).

### Channels

- D14: four channel docs:
  - `x`, "X": audience `agent_builder`; format: a short real-run post with the command and its output, a thread for a
    longer run; cadence: 1 post a week, in English and Thai; measures: follower count (PG-01), link clicks to the
    blog and repository.
  - `linkedin`, "LinkedIn": audience `agent_builder` and `team_lead`; format: a real-run post with a takeaway for
    teams; cadence: 1 post a week, in English and Thai; measures: follower count (PG-01), workshop inquiries (PG-03).
  - `blog`, "Blog": audience `agent_builder` and `team_lead`; format: a step-by-step walkthrough of one real run;
    cadence: 1 post a month, in English; measures: readers who follow its link to the repository.
  - `github`, "Specstone GitHub repository": audience `agent_builder`; format: README and release notes; cadence: each
    Specstone release; measures: stars and issues opened.

### Glossary

- D15: glossary:glossary#terms adds **Inquiry** — a message from a Team lead or Meetup organizer asking for a
  workshop or a talk, sent through the contact link on Nonthawit's X or LinkedIn profile or the blog.

### PRD features

- D16: four new top features; the feature guide's first placement question answers no, since no feature exists yet.
  No pattern fits: product_launch, promotion, referral, and retention each need a launch date, a sale, a reward
  program, or a retention program the brand does not run, so each feature leaves `patterns:` out.
- D17: feature `real_run_posts`, "Real-run posts": `persona: agent_builder`, `goals: PG-01`, `vision: PV-01`,
  `system: Social posts`. One story, "Developer follows a real run in a post", As a Developer who uses Claude Code,
  Codex, or Cursor.
  - D17a (decided): when a week ends, the brand has published, on each of X and LinkedIn, ≥ 1 English real-run post
    and ≥ 1 Thai real-run post of the same run that week: two separate posts per channel, never one bilingual post
    (Owner answer A2). The X and LinkedIn channel cadences say the same.
  - D17b (decided): when a real-run post is published, it shows ≥ 1 command with its unedited output from the run.
  - D17c (decided): when the run in a post failed, the post shows the failure and the step that fixed it, never a
    rerun that hides the failure.
  - D17e (decided): when a run failed and no fix is found yet, its post is held until a fix is found, and that week
    counts toward D17a only through another real-run post whose run worked or was fixed (Owner answer A3).
  - D17d (decided): when a draft post holds a claim about Specstone with no backing link, the post is not published
    until the link is added or the claim is cut (cites NFR-Sa01).
- D18: feature `monthly_blog_walkthrough`, "Monthly blog walkthrough": `persona: agent_builder, team_lead`,
  `goals: PG-01`, `vision: PV-01`, `system: Blog`. One story, "Developer repeats a run from the blog", As a
  Developer.
  - D18a (decided): when a calendar month ends, the blog holds ≥ 1 walkthrough published that month.
  - D18b (decided): when a walkthrough is published, each of its steps shows the command and its output, and its end
    names the Specstone release the run used, with a link to it.
- D19: feature `meetup_talks`, "Meetup talks": `persona: meetup_organizer`, `goals: PG-02`, `vision: PV-01`,
  `system: Meetup talks`. Two stories:
  - "Meetup organizer invites a real-run talk", As a Meetup organizer:
    - D19a (decided): when an organizer's talk inquiry arrives, the reply (within NFR-P01's bound) holds a talk title,
      a one-paragraph abstract, a 30-minute length, and the yes or no for the date asked.
    - D19b (decided): when the date asked does not suit Nonthawit, the reply offers ≥ 2 other dates.
    - D19c (decided): when an inquiry asks for a podcast or a topic outside spec-driven development with AI coding
      agents, the reply declines it.
    - D19d (decided): when a talk is given, it shows a live Specstone run, and the talk's slides end with a link to
      the repository.
  - "Owner proposes a talk to a meetup", As the Owner:
    - D19e (decided): when a calendar month ends, the Owner has sent ≥ 1 talk proposal to a developer meetup in
      Thailand or Southeast Asia, each holding a title, an abstract, and a link to one real-run post.
- D20: feature `team_workshop`, "Team workshop": `persona: team_lead`, `goals: PG-03`, `vision: PV-01`,
  `system: Workshop`. Two stories:
  - "Team lead books a workshop", As a Team lead:
    - D20a (decided): when a team lead's workshop inquiry arrives, the reply (within NFR-P01's bound) holds the
      workshop outline, ≥ 2 date options, the online or on-site choice, and a quote.
    - D20b (decided): when the team lead confirms a date in writing, the booking counts toward PG-03.
    - D20c (decided): when the team uses none of Claude Code, Codex, or Cursor, the reply says the workshop runs on one
      of those three and asks whether the team can use one.
  - "Team approves its first spec in the workshop", As a Team lead:
    - D20d (decided): when the half-day workshop ends, 4 hours ± 30 minutes after it starts, the team's own repository
      holds ≥ 1 Specstone doc the team approved during the workshop.
    - D20e (decided): when the team cannot run Specstone on its own repository during the workshop, the team runs it
      on a new empty repository instead, and the end state of D20d holds there.
- D21: features:features keeps its Systems rows and diagram; its catalog fills from the four features by
  `specstone format`.

## Reach

- project:project
- goal:goal
- glossary:glossary
- gnfr:gnfr
- features:features

## Left to the builder

- The wording, images, and scheduling of each post, walkthrough, proposal, and reply.
- The talk deck and the workshop material.
- The contact link's target, such as a form or an email address.

## Open questions

None.

## Owner answers to the builder check

- A1: keep the Specstone GitHub repository; Nonthawit names it as a channel, so its GitHub host is his own statement,
  and stars stay a channel measure. Replace the "community of issues and discussions" line with developers who open
  issues on the repository; claim no community and no Discussions board.
- A2: on each of X and LinkedIn, each week takes one English post and one Thai post of the same run, two separate
  posts, never one bilingual post.
- A3: a failed run with no fix yet holds its post until a fix is found; that week counts only through another
  real-run post whose run worked or was fixed.

## Calls made

- C1: positioning:positioning#value narrows "their own language" to Thai readers getting the method in Thai, since only
  English and Thai are offered.
- C2: fr:team_workshop/approve_first_spec/first_approved_spec#rationale credits the 4 hours ± 30 minutes bound to the
  Owner's decision on the half-day length, never to the glossary.
- C3: glossary:glossary#terms Real run covers a live or a recorded session, so a real-run talk's live run fits the term.
- C4: each persona's Sources lists every section's content as proto beliefs to test, the writer's additions
  included; the Owner accepts those additions as beliefs.
- C5: loyalty:loyalty#retention and #rewards stay as the marketing plan with no PRD story; a release post counts as a
  weekly real-run post under D17a, and the repost reward is content work outside the docs.
