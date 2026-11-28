---
approved: "c5d7e419c713"
---

# Feature map

## Features

<!-- specstone:generated feature_catalog (do not edit) -->
4 features · 6 stories · 4 planned

| Feature | What it does | Status | Stories | Serves |
|---|---|---|---|---|
| [Real-run posts](features/f01_real_run_posts/FEATURE.md) | Weekly real-run posts on X and LinkedIn show developers Specstone at work. | planned | 0/1 | PV-01, PG-01 |
| [Monthly blog walkthrough](features/f02_monthly_blog_walkthrough/FEATURE.md) | A monthly blog walkthrough lets developers repeat one real run step by step. | planned | 0/1 | PV-01, PG-01 |
| [Meetup talks](features/f03_meetup_talks/FEATURE.md) | Real-run talks at developer meetups give organizers a live demo to repeat. | planned | 0/2 | PV-01, PG-02 |
| [Team workshop](features/f04_team_workshop/FEATURE.md) | A half-day workshop leaves a dev team with its first approved spec. | planned | 0/2 | PV-01, PG-03 |
<!-- specstone:generated end -->

## System interaction diagram

```mermaid
flowchart LR
  Owner --> Social["Social posts"]
  Owner --> Blog
  Owner --> Repo["Specstone repository"]
  Owner --> Workshop
  Owner --> Talks["Meetup talks"]
  Developer --> Social
  Developer --> Blog
  Developer --> Repo
  TeamLead["Team lead"] --> Workshop
  Organizer["Meetup organizer"] --> Talks
  Social --> X
  Social --> LinkedIn
  Repo --> GitHub
```

## Systems

| System | Description |
|---|---|
| Social posts | Nonthawit's X and LinkedIn posts, in English and Thai. |
| Blog | Nonthawit's blog, with one post a month. |
| Specstone repository | The Specstone GitHub repository and its releases. |
| Workshop | The half-day workshop for dev teams adopting AI coding agents. |
| Meetup talks | Nonthawit's talks at developer meetups. |
