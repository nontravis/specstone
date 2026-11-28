---
approved: "4f4ce9fb075e"
---

# Feature map

## Features

<!-- specstone:generated feature_catalog (do not edit) -->
2 features · 10 stories · 2 planned

| Feature | What it does | Status | Stories | Serves |
|---|---|---|---|---|
| [Account access](features/f01_account_access/FEATURE.md) | A User gets a private account and signs in from any browser. | planned | 0/4 | PV-01, PG-01 |
| [Today's tasks](features/f02_today_tasks/FEATURE.md) | A User sees today's tasks on one calm list and keeps them done. | planned | 0/6 | PV-01, PG-01 |
<!-- specstone:generated end -->

## System interaction diagram

```mermaid
flowchart LR
  User --> WebApp["Tidy web app"]
  WebApp --> API["Tidy API"]
  API --> DB["PostgreSQL database"]
  API --> Email["Email delivery service"]
```

## Systems

| System | Description |
|---|---|
| Tidy web app | The browser app where a user signs in and manages their tasks on desktop and phone. |
