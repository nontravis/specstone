---
approved: "f376289eb417"
---

# Feature map

## Features

<!-- specstone:generated feature_catalog (do not edit) -->
1 features · 0 stories · 1 planned

| Feature | What it does | Status | Stories | Serves |
|---|---|---|---|---|
| [Start the next project with Specstone](features/f01_launch_campaign/FEATURE.md) | Brings Developers who build with AI agents to start their next project with Specstone. | planned | 0/0 | PV-01, PG-01, PG-02 |
<!-- specstone:generated end -->

## System interaction diagram

```mermaid
flowchart LR
  Owner --> Campaign["Launch campaign"]
  Campaign --> Platforms["X, LinkedIn, Reddit, Hacker News, Facebook groups, YouTube"]
  Developer --> Platforms
  Platforms --> Repo["Specstone GitHub repository"]
  Developer --> Repo
```

## Systems

| System | Description |
|---|---|
| Launch campaign | The four weeks of posts and the demo video that bring Developers to Specstone. |
| Specstone repository | The public GitHub repository, with its README and the README survey. |
