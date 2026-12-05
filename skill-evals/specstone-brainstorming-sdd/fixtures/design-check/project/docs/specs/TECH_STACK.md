---
approved: "c5039ae05d8a"
---

# Tech stack

## Stack

| Slot | Choice | Version | Why |
|---|---|---|---|
| Language | Python | 3.12 | the Cook's machines have it |
| Architecture | one CLI process | n/a | no server is needed |
| API protocol | none | n/a | no remote caller |
| Storage | a YAML settings file and a CSV item file | n/a | the Cook edits both by hand |
| Auth / Identity | none | n/a | one local user |
| Frontend framework | terminal output | n/a | no screen beyond the terminal |
| Repo layout | one package | n/a | one tool |
| Primary dependencies | PyYAML, the settings file parser | 6.0.3 | the settings file is YAML |
| Testing | pytest | 8.3 | the team knows it |
| Target platform | macOS and Linux | n/a | the Cook's machines |

## Naming

| Concept | Canonical noun | Casing |
|---|---|---|
| settings file key | key | snake_case |
