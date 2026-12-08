# Architecture

An overview of how the cat shelter app is built: its components, how the backend is organized, how a request flows through it, how authentication works, and how dates and times are handled.

This document describes the system; it does not make decisions. Each decision lives in an ADR ([index](adr/README.md)), and when the two disagree, the accepted ADR wins and this document gets fixed. Day-to-day conventions and commands are in [AGENTS.md](../AGENTS.md); phases and scope are in [roadmap.md](roadmap.md).

> **Status (v0.1).** Built so far: the API skeleton (`services/api`: app factory, settings, `/api/v1/health`), the database layer (SQLAlchemy session per request, Alembic), the module boundary checks, backend CI, and the Docker Compose environment (database and API). The frontend, authentication, and the domain modules are planned; this document marks each part as **built**, **planned**, or **pending decision**.

## Components

```mermaid
flowchart LR
    user["Volunteer / coordinator<br/>(browser, mostly mobile)"]
    subgraph compose["Docker Compose (local)"]
        fe["frontend<br/>React + TypeScript + Vite"]
        api["api<br/>FastAPI (services/api)"]
        db[("db<br/>PostgreSQL 16")]
    end
    user -- "HTML / JS" --> fe
    user -- "REST/JSON under /api/v1<br/>session cookie" --> api
    api -- "SQLAlchemy 2" --> db
```

| Component | What it is | Status |
|---|---|---|
| `frontend/` | Single-page app. Talks only to the API; holds no business rules. | Planned (v0.1) |
| `services/api/` | The only backend: a modular monolith split by domain ([ADR 0003](adr/0003-use-modular-backend.md)). | Skeleton built |
| PostgreSQL 16 | One database, one Alembic migration history. | Built |
| `docker-compose.yml` | Runs all three locally with hot reload; the API applies migrations on start. | Built for `db` and `api`; `frontend` planned (v0.1) |
| Google Cloud | Production. | Pending decision (Phase 1) |

The browser calls the API directly: in local development the frontend runs on its own origin (`http://localhost:5173` by default), so the API allows it through CORS with credentials (`CORS_ORIGINS`, explicit origins only, never `*`). [ADR 0006](adr/0006-design-the-http-api-as-resource-oriented-rest.md) requires the frontend and the API to be served same-site in production (a `SameSite=Lax` session cookie needs it); how that is done is part of the deployment decision.

## Backend

### Modules

The backend is one deployable service split into domain modules under `app/modules/<domain>/`. The binding rules are in [ADR 0003](adr/0003-use-modular-backend.md); this is the short version.

```mermaid
flowchart TB
    main["app/main.py<br/>create_app(): mounts each module's router,<br/>wires CurrentUserProvider"]
    subgraph modules["app/modules"]
        auth["auth"]
        users["users"]
        shifts["shifts"]
    end
    core["app/core<br/>config, db session, security primitives,<br/>Role enum, get_current_user, require_role"]
    main --> modules
    main --> core
    modules --> core
    shifts -- "service + schemas only" --> users
    auth -- "service + schemas only" --> users
```

The arrows between modules are examples of the allowed direction, not a fixed dependency list.

- **Inside a module:** `router.py` (HTTP only) → `service.py` (business rules; a service class and its `get_<module>_service` provider) → `repository.py` (every SQLAlchemy query for the module's tables) → `models.py`. DTOs live in `schemas.py`. Services and repositories are built per request with `Depends`, so tests can swap either for a fake.
- **Between modules:** a module may import another module's `service` and `schemas` only, and receives that service through `Depends`. Never its `models`, `repository`, or `router`, and never its tables.
- **`app/core/`:** shared infrastructure with no domain logic, and it imports no module.
- **Checked in CI:** `import-linter` contracts in `services/api/pyproject.toml` fail the build on a forbidden import. A new module is covered automatically by the `app.modules.*` pattern.
- **The app factory:** there is no module-level app. `uvicorn app.main:create_app --factory` builds it, so importing `app.main` reads no configuration and tests can pass their own `Settings`.

Planned modules for v0: `auth` (`POST /auth/login` and `/auth/logout`), `users` (users, roles, activation, and the current user as `/users/me`), and `shifts` (shifts and assignments). Later phases add modules rather than growing these (see [roadmap.md](roadmap.md)).

### Request lifecycle and transactions

One database session per request, shared by every repository in that request. `core.db.get_db` is the unit of work: it commits after the endpoint returns and before the response is sent, and rolls back on any exception. Services and repositories never commit.

```mermaid
sequenceDiagram
    participant C as Client
    participant R as router
    participant S as service
    participant O as other module's service
    participant Rp as repository
    participant DB as PostgreSQL (one session)
    C->>R: HTTP request
    R->>R: parse into DTOs, get_current_user / require_role
    R->>S: call with DTOs
    S->>O: (if needed) call with DTOs
    O->>DB: queries through its own repository
    S->>Rp: read / write
    Rp->>DB: queries
    S-->>R: DTO or domain error
    R->>DB: get_db commits (or rolls back on error)
    R-->>C: response, sent only after the commit
```

Because the whole request shares one session, an operation that spans modules (signing up for a shift checks the user and the shift's capacity) is a single transaction. A failed commit returns an error, never a false success.

### Data

- One PostgreSQL database. Each table belongs to exactly one module, and only that module's repository reads or writes it.
- Foreign keys across modules are allowed and always declare `ON DELETE`; across modules the default is `RESTRICT`, so nothing in one module cascades into another's data. Inside a module, `CASCADE` is fine where the child means nothing without its parent.
- No ORM `relationship()` across modules: data from another module comes through its service.
- Users are soft-deleted (deactivated), never deleted physically, so the shift history keeps who was on each shift. The `users` repository excludes them from every "active users" query.
- Schema changes go through Alembic migrations. `migrations/env.py` is the only place that imports every module's `models`, to build the metadata for autogenerate. Only one session at a time generates migrations, to avoid parallel heads.

## Authentication and authorization

*(Planned: v0.2.)* Login is required for everything except the health check; there is no public sign-up, coordinators create users. Authorization is always enforced in the backend; the frontend only hides what does not apply.

```mermaid
sequenceDiagram
    participant B as Browser
    participant A as auth module
    participant U as users module
    participant Core as core (get_current_user)
    B->>A: POST login (email, password)
    A->>U: look up active user
    A->>A: verify Argon2 hash
    A-->>B: Set-Cookie: session JWT (httpOnly)
    Note over B: later requests send the cookie automatically
    B->>Core: any protected request (cookie)
    Core->>Core: decode and verify JWT (SECRET_KEY)
    Core->>U: CurrentUserProvider: load user by id
    U-->>Core: user (only if active), with current role
    Core-->>B: 401 if missing / invalid / inactive
    Note over Core: require_role(Role.COORDINATOR) returns 403 on a wrong role
```

- **Session:** a JWT signed with `SECRET_KEY`, sent in an `httpOnly` cookie so page scripts cannot read it. Passwords are hashed with Argon2.
- **Current user:** `core` defines a `CurrentUserProvider` protocol; the `users` module implements it, and `app/main.py` wires it in. The user is read from the database on every authenticated request, so deactivating someone or changing their role takes effect at once, not when the token expires.
- **Roles:** the `Role` enum (`volunteer`, `coordinator`) lives in `core`, since every module uses it to protect endpoints. What each role may do is in [permissions.md](permissions.md).
- **Cookie and CSRF** ([ADR 0006](adr/0006-design-the-http-api-as-resource-oriented-rest.md)): the cookie is `httpOnly`, `SameSite=Lax`, and `Secure` outside local development. There is no CSRF token in v0. Instead, every `POST`, `PATCH`, and `DELETE` (login and logout included) must be sent with `Content-Type: application/json`, or it is rejected with `415` before it reaches a router, and the frontend and the API are served same-site. The cookie attributes alone don't cover CSRF: breaking either of the other two conditions reopens it.
- **Pending decision:** token lifetime and renewal, and what logout does. This is a candidate ADR to accept before the v0.2 authentication work starts.

## Dates and time zones

- **Storage:** every instant is stored in UTC, in `timestamptz` columns. Shifts are stored as start and end instants.
- **The shelter's time zone:** one per deployment, from the `TIMEZONE` setting (an IANA name such as `America/Argentina/Buenos_Aires`; default `UTC`). It is configuration, not per-user data.
- **Display:** conversion to the shelter's time zone happens at display time, so a shift shows the shelter's local time whatever time zone the viewer's phone is in.
- **On the wire** ([ADR 0006](adr/0006-design-the-http-api-as-resource-oriented-rest.md)): ISO 8601 strings in UTC with an explicit offset. The frontend reads the shelter's time zone from the read-only `GET /api/v1/settings` resource and loads it before it formats any date.
- **Pending decision:** where "a day" is computed. A calendar week or month is a range of shelter-local days, so its boundaries must be converted to UTC with the shelter's time zone, which matters around daylight-saving changes. This is a candidate ADR to accept before the v0.3 shifts work.

## Configuration

The API reads its settings from environment variables (`app/core/config.py`, documented in [.env.example](../.env.example)). Locally they come from `.env`; in Docker Compose and in production, from the environment.

| Variable | Purpose |
|---|---|
| `ENVIRONMENT` | `local` or `production` (the default). Outside `local`, `DATABASE_URL` and `SECRET_KEY` are required, and the published development key is rejected. |
| `DATABASE_URL` | SQLAlchemy connection URL. |
| `SECRET_KEY` | Signs session tokens. |
| `CORS_ORIGINS` | Comma-separated origins allowed to call the API with cookies; `*` is refused. |
| `TIMEZONE` | The shelter's IANA time zone, used for display only. |

Secrets never go in the repo; every new variable is documented in `.env.example`.

## Frontend

*(Planned: v0.1 scaffold, v0.2 onwards.)*

- React + TypeScript (`strict`) + Vite, function components.
- `src/api/` holds the hand-written HTTP client and the API's TypeScript types. Every request is sent with credentials, so the session cookie travels with it. The types are generated with `openapi-typescript` from the OpenAPI document the backend exports (`python -m app.export_openapi`) and committed; CI regenerates them and fails if they don't match the API ([ADR 0006](adr/0006-design-the-http-api-as-resource-oriented-rest.md)).
- `src/features/<domain>/` mirrors the backend's domains; `src/components/` is the design system; `src/routes/` guards routes by role using `GET /users/me`.
- Styling follows [design.md](design.md): design tokens only, mobile-first, WCAG 2.1 AA. The styling approach (Tailwind fed by the tokens, or CSS Modules) is a pending decision.
- UI text ([ADR 0008](adr/0008-internationalize-the-frontend-with-react-i18next.md)): react-i18next with one JSON file per language in `src/locales/` (Catalan by default, Spanish, English). Components never contain UI text, and codes from the API (statuses, error `code`s) are turned into text in the frontend. Dates and numbers are formatted with `Intl` in the active language and the shelter's time zone.
- `design/figma-make/` is a reference snapshot of the prototype; `frontend/` never imports it.

## Quality gates

- **CI** (`.github/workflows/ci.yml`) runs on pull requests to `main` and on pushes to `main`. Backend job: `ruff` lint and format check, `import-linter`, and `pytest` against a PostgreSQL 16 service. Repository job: the pre-commit hooks on every file, except `ruff-check`, `ruff-format`, and `gitleaks`, which run in their own steps, and a `gitleaks` scan of the git history. Frontend checks join when the frontend exists.
- **pre-commit** runs the fast checks locally from the versioned `.githooks/pre-commit`: `end-of-file-fixer`, `trailing-whitespace`, `check-yaml`, `check-added-large-files`, `ruff` (check and format), and `gitleaks`; `.githooks/pre-push` blocks pushes to `main` ([ADR 0002](adr/0002-merge-changes-into-main-through-pull-requests.md)).
- **GitHub ruleset** on `main` requires a pull request and the `Backend` and `Repository checks` jobs to pass, allows only rebase merges, and blocks force pushes and deletion ([ADR 0009](adr/0009-protect-main-with-a-github-ruleset.md)). PRs that touch a guardrail path also need a review from a code owner in `.github/CODEOWNERS` ([ADR 0010](adr/0010-require-approval-on-guardrails-with-codeowners.md)).

## Decisions

Accepted decisions that shape this architecture:

- [ADR 0001](adr/0001-record-architecture-decisions-in-reviewed-pull-requests.md): architecture decisions are recorded as ADRs in reviewed pull requests.
- [ADR 0002](adr/0002-merge-changes-into-main-through-pull-requests.md): every change reaches `main` through a pull request.
- [ADR 0003](adr/0003-use-modular-backend.md): one backend split into domain modules, with the rules summarized above.
- [ADR 0006](adr/0006-design-the-http-api-as-resource-oriented-rest.md): resource-oriented REST, problem-details errors, paginated envelopes, the session cookie and CSRF rules, dates on the wire, and types generated from OpenAPI.
- [ADR 0007](adr/0007-version-apps-independently-with-release-please.md): the API and the frontend are versioned independently with SemVer, by release-please from Conventional Commits.
- [ADR 0008](adr/0008-internationalize-the-frontend-with-react-i18next.md): the UI is translated with react-i18next (Catalan, Spanish, English).

Open, and tracked as ADRs (proposed or still to write):

- Production deployment on Google Cloud and how its infrastructure is provisioned (Phase 1).
- Session token lifetime, renewal, and logout (before v0.2).
- How calendar day boundaries are computed in the shelter's time zone (before v0.3).
- The frontend's styling approach (with the design system).
- Whether to introduce domain events and how background and scheduled work runs (Phase 1 notifications).

When one of these is accepted, link it here and update the affected section in the same pull request.
