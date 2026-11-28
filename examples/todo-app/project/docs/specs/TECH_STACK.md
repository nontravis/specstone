---
approved: "fac5f001e7c6"
code:
  - apps/web/
  - apps/api/
  - packages/design-system/
---

# Tech stack

## Stack

| Slot | Choice | Version | Why |
|---|---|---|---|
| Language | TypeScript | 5.9 | One language across the web app, the API, and the design system. |
| Architecture | Single-page web app calling a REST API that stores data in PostgreSQL | n/a | The smallest shape that serves one person on desktop and phone browsers. |
| API protocol | REST over HTTPS with JSON bodies | OpenAPI 3.1 | One task resource needs no query language. |
| Storage | PostgreSQL | 18 | A managed relational store with strong defaults and daily backups. |
| Auth / Identity | Email and password with server-side session cookies | n/a | No third-party identity provider is needed for one-person accounts. |
| Frontend framework | React with Vite | React 19.2, Vite 7.1 | A common, well-supported single-page app stack. |
| Repo layout | pnpm workspace monorepo | pnpm 10 | The web app, the API, and the design system share types in one repo. |
| Primary dependencies | Fastify, Drizzle ORM, Zod, React Router | Fastify 5.6, Drizzle ORM 0.44, Zod 4.1, React Router 7.9 | Small, typed libraries for the API, the database, validation, and routing. |
| Password hashing | Argon2id via @node-rs/argon2 | 2.0 | The OWASP-recommended password hash. |
| Testing | Vitest for unit and integration, Playwright for end to end | Vitest 4.0, Playwright 1.56 | Fast TypeScript-native tests and real-browser runs. |
| Target platform | Node.js on AWS ECS Fargate, Amazon RDS for PostgreSQL, Amazon SES for email, S3 with CloudFront for the web app | Node.js 24 LTS | One cloud provider covers compute, database, email, and static hosting. |

## Constraints

- Every service runs in one AWS account and one AWS region.
- Secrets live in AWS Secrets Manager; the repo holds no secret.

## Naming

- **Task** is the canonical noun for an item of work; never "todo" or "item" in code, API, or UI.
- **Account** is the canonical noun for a user's sign-in identity; the role stays `User`.
- **Today list** is the canonical name of the main screen.
- TypeScript files use `kebab-case.ts`; types and React components use `PascalCase`; variables and functions use `camelCase`.
- Database tables and columns use `snake_case`, with plural table names such as `tasks`.
- API paths use plural `kebab-case` nouns, such as `/tasks`; JSON fields use `camelCase`.
- Design tokens use CSS custom properties named `--tidy-<group>-<name>`, such as `--tidy-color-text`.

## Avoid

| What | Why |
|---|---|
| GraphQL | One task resource is served by plain REST. |
| Third-party UI component kits | Tidy owns its design system and its three components. |
| Runtime CSS-in-JS | Tokens ship as CSS custom properties that switch light and dark mode with no runtime cost. |
