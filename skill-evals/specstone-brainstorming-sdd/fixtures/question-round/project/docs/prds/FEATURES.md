---
approved: "7df88b824eff"
---

# Feature map

## Features

<!-- specstone:generated feature_catalog (do not edit) -->
1 features · 2 stories · 1 planned

| Feature | What it does | Status | Stories | Serves |
|---|---|---|---|---|
| [Expiry alerts](features/f01_expiry_alerts/FEATURE.md) | The Cook sees each pantry item before it expires. | planned | 0/2 | PV-01 |
<!-- specstone:generated end -->

## System interaction diagram

```mermaid
flowchart LR
  Cook --> Pantry[Pantry CLI]
  Pantry --> Settings[Settings file]
```

## Systems

| System | Description |
|---|---|
| Pantry CLI | The terminal tool that lists pantry items near expiry. |
