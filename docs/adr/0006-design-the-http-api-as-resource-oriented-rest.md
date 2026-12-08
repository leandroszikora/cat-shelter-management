# 0006. Design the HTTP API as resource-oriented REST with Pydantic DTOs

Date: 2026-12-07

## Status

Proposed

## Context

- The frontend only talks to the backend through a JSON API under `/api/v1` (`AGENTS.md`). That API is the contract between the two halves of the team: one engineer builds screens against it while the other builds the endpoints, often in parallel, sometimes against an agreed contract before the endpoint exists.
- Each engineer works with their own agent. Without written conventions, each agent picks its own: `POST /createUser` next to `POST /users`, `{"detail": ...}` errors next to `{"error": ...}`, ORM objects serialized straight to JSON. Every difference costs frontend code to handle it.
- The stack already includes FastAPI and Pydantic v2 (`AGENTS.md`). FastAPI generates an OpenAPI document from the Pydantic models declared on each endpoint. [ADR 0003](0003-use-modular-backend.md) already makes each module's Pydantic `schemas` part of its public interface.
- The v0 backlog sketches endpoints that mix styles: CRUD on `/users` and `/shifts`, actions such as `POST /shifts/{id}/signup`, `GET /me/shifts`, and `/auth/login`.
- The session is a JWT in an `httpOnly` cookie (`AGENTS.md`). The browser sends that cookie on every request to the API, including requests another site triggers, so every state-changing endpoint is a cross-site request forgery (CSRF) target unless the API defends against it.
- The shelter's time zone is a backend setting (`TIMEZONE`), not the time zone of whoever opens the app: a coordinator abroad must still see shifts in the shelter's local time.
- The UI languages are not decided yet (`AGENTS.md`), so the API cannot send user-facing text in a given language.
- Data volumes are small: a shelter has tens to hundreds of volunteers and a few hundred shifts a month (estimate as of 2026-12-07).

Options considered for the API style:

1. **Resource-oriented REST**: URLs name resources (plural nouns), HTTP methods name the action, status codes carry the outcome. Well known, maps directly onto FastAPI routers and HTTP tooling, and the OpenAPI document describes it fully.
2. **RPC over HTTP** (`POST /createUser`, `POST /signUpForShift`): easy to name any action, but every endpoint is a special case, and status codes and methods stop meaning anything.
3. **GraphQL**: flexible queries for the frontend, but one more technology for a two-person team, a different authorization and caching model, and no need for it in v0's screens.

Within option 1, these details were weighed:

- **Updates:** `PATCH` (partial), `PUT` (full replacement), or both. The screens change one or two fields at a time; `PUT` makes the client resend everything and can overwrite concurrent changes.
- **Actions that aren't CRUD** (signing up for a shift, logging in): verb endpoints (`POST /shifts/{id}/signup`) are easy to read but break "no verbs in paths" and make every action a special case; modeling everything as a resource, login included (`POST /auth/sessions`), is consistent but less obvious for login, which every developer expects at `/auth/login`.
- **Errors:** FastAPI's defaults (`{"detail": "..."}`, plus a different shape for validation errors), a custom envelope, or RFC 9457 problem details. The defaults force the frontend to branch on English text.
- **Collections:** a bare JSON array (adding pagination later breaks every client), an envelope with `limit`/`offset`, or cursor pagination (robust for huge or fast-changing lists, which we don't have, and no jumping to page N).
- **JSON field names:** `snake_case` (what Python and the database use, no configuration) or `camelCase` (idiomatic in TypeScript, but needs aliases on every DTO, kept consistent in query parameters and errors too).
- **Frontend types:** written by hand (rule 4 then depends on discipline), generated from the OpenAPI document, or a fully generated client (less hand-written code, less control over calls and error handling).

## Decision

We will design the HTTP API as **resource-oriented REST under `/api/v1`**, with **Pydantic v2 models as the DTOs for every request and response body**.

**Resources and methods**

- URLs name resources with plural, lowercase, kebab-case nouns; no verbs in paths. Collections and items: `GET /users` (list), `POST /users` (create), `GET /users/{id}` (one), `PATCH /users/{id}` (partial update), `DELETE /users/{id}` (delete).
- Updates use **`PATCH` only**, with partial bodies: only the fields sent are applied. We don't offer `PUT`.
- Relationships are nested at most one level: `/shifts/{id}/assignments`.
- **Actions are modeled as resources.** Signing up for a shift creates an assignment, and dropping out deletes it:
  - `POST /shifts/{id}/assignments` with an empty body signs up the current user; with `{"user_id": ...}` a coordinator assigns someone.
  - `DELETE /shifts/{id}/assignments/{user_id}` removes an assignment.
- **`me`** is an alias for the current user's id wherever a user id goes in a path: `GET /users/me`, `GET /users/me/shifts`, `PATCH /users/me/password`, `DELETE /shifts/{id}/assignments/me`.
- **Login and logout are the one exception:** `POST /auth/login` and `POST /auth/logout`, because that convention is universal and a session isn't a resource the client manages.
- Filtering, sorting, and ranges are query parameters on the collection: `GET /shifts?from=...&to=...`, `GET /users?role=volunteer`.
- Shelter-wide configuration that the frontend needs is a read-only singleton resource: `GET /settings` (for example `{"timezone": "America/Argentina/Buenos_Aires"}`).

**Session cookie and CSRF**

- The session cookie is `httpOnly`, `SameSite=Lax`, and `Secure` everywhere except local development.
- Every `POST`, `PATCH`, and `DELETE`, `POST /auth/login` and `/auth/logout` included, must be sent with `Content-Type: application/json`; anything else is rejected with `415` before it reaches the router. An HTML form on another site can't send JSON, and a script on another site can't send it without a CORS preflight.
- CORS allows an explicit list of origins (never `*`) with credentials; any other origin fails the preflight.
- The frontend and the API are served **same-site** (the frontend proxying `/api`, or subdomains of one registrable domain), otherwise a `SameSite=Lax` cookie never reaches the API. How that is done belongs to the deployment decision, not to this one.
- No CSRF token or custom header in v0: the rules above cover it while those conditions hold. If they stop holding (for example, an endpoint that must accept form posts), we add a double-submit token.

**Status codes**

- `200` read or update, `201` create (body = the created resource), `204` delete (no body).
- `400` malformed request, `401` not authenticated, `403` authenticated but not allowed, `404` not found (also for resources the user may not know exist), `409` conflict with the current state (shift full, capacity below assignments), `422` validation error.

**DTOs (Pydantic)**

- Every endpoint declares its request model and `response_model`. Endpoints never return SQLAlchemy objects or plain dicts.
- DTOs live in each module's `schemas.py` and are separate from the SQLAlchemy models in `models.py`. Naming: `<Resource>Create`, `<Resource>Update` (all fields optional, for `PATCH`), `<Resource>Read`.
- Fields are **`snake_case`** in JSON, the same names as in Python. No aliases.
- Dates and times are ISO 8601 strings in UTC with an explicit offset. The frontend always displays them in the **shelter's time zone**, which it reads from `GET /settings`, never in the browser's time zone.

**Errors**

- Every error response is an **RFC 9457 problem details** object (`Content-Type: application/problem+json`) with `type`, `title`, `status`, and `detail`, plus a **stable machine-readable `code`** (for example `shift_full`, `capacity_below_assignments`, `not_authenticated`).
- The frontend picks the message to show from `code`, in the UI's language. `detail` is for developers and logs, never shown to users as is.
- Validation errors (`422`) use `code: "validation_error"` and an `errors` list with the `field` and a `code` per problem. FastAPI's default handlers are replaced so every error has this shape.

**Collections**

- Every collection endpoint returns an **envelope**: `{"items": [...], "total": N, "limit": L, "offset": O}`, paginated with `limit` and `offset` query parameters. Each endpoint sets a default and a maximum `limit`.

**Contract**

- The OpenAPI document that FastAPI generates is the source of truth for the contract. A change to it is an API change (`AGENTS.md` rule 4).
- The backend exports that document without running a server: a script (`python -m app.export_openapi`) calls `create_app().openapi()` with `ENVIRONMENT=local` and writes `openapi.json`. CI runs it in the backend job and passes the file to the frontend job, which doesn't install the backend.
- The frontend's TypeScript types are **generated from that file** with `openapi-typescript` into `frontend/src/api/`, and committed. CI regenerates them and fails if the committed types don't match the API. The HTTP client itself stays hand-written.

## Consequences

Easier:

- Anyone, person or agent, can guess an endpoint's URL, method, and status codes from the resource name.
- Pydantic validates every input at the edge and documents every output; invalid data never reaches a service.
- The frontend can work against the OpenAPI contract before the endpoint exists, and a DTO change that isn't reflected in the frontend types fails CI instead of failing at runtime.
- Separating DTOs from ORM models means the database schema can change without changing the API, and internal fields (`password_hash`) can't leak by accident.
- Errors keyed by `code` keep the API independent of the UI languages, which are still undecided.
- The collection envelope lets us add pagination or metadata to any list without breaking clients.
- CSRF protection comes from cookie and content-type rules the framework enforces in one place, with no token to issue, store, or send from every screen.
- Every user sees shift times in the shelter's time zone, wherever they are.

Harder:

- More classes: each resource usually needs `Create`, `Update`, and `Read` DTOs plus the ORM model, and mapping between them.
- Custom exception handlers have to turn every error, including FastAPI's and Pydantic's, into problem details; the error `code` values become part of the contract and need to be documented and kept stable.
- `PATCH` needs care to tell "field not sent" from "field set to null" (`exclude_unset`).
- The `me` alias has to be resolved consistently in every path that takes a user id.
- `snake_case` fields look unidiomatic in TypeScript (`shift.starts_at`).
- Generating types adds a dev dependency to the frontend and one more CI check; whoever changes a DTO has to regenerate and commit the types in the same PR.
- `limit`/`offset` pagination can skip or repeat rows if the list changes between pages; acceptable at our volumes.
- The CSRF defense depends on the API never accepting non-JSON state-changing requests and on a same-site deployment; breaking either one reopens CSRF. Default `*.run.app` URLs are cross-site, so the deployment needs a proxy or a shared domain before the session cookie works there.
- The frontend has to load `GET /settings` before it formats any date.

Pending decisions:

- How the frontend and the API are served same-site in production (proxy or shared domain), in the deployment ADR.
- How API versions evolve beyond `/api/v1` (when a breaking change is allowed, and how long `v1` lives).
