# 0003. Use a modular backend split by domain

Date: 2026-12-07

## Status

Proposed

## Context

- Two engineers (Carla and Leandro) build the project, each with their own coding agent, often in parallel sessions. There is no dedicated ops person.
- v0 covers three domains: authentication, users and roles, and shifts. Phase 1 adds recurring shifts, shift swaps, email notifications and reminders (which need background or scheduled work), and invitations. Phase 2+ ideas add cats, adoptions and foster homes, inventory, and reports. The domains are small but many, and they reference each other (a shift assignment points to a user; a notification is triggered by a shift change).
- Everything runs locally with Docker Compose. Production will be on Google Cloud; the exact target is not decided yet (as of 2026-12-07 the working proposal is Cloud Run + Cloud SQL for PostgreSQL).
- The stack is already chosen (`AGENTS.md`): Python 3.12, FastAPI, SQLAlchemy 2, Alembic, PostgreSQL 16, with a React frontend that only talks to a REST API under `/api/v1`.
- Agents tend to take the shortest path. Without a clear structure and boundaries, code from different domains ends up tangled, which makes parallel work conflict-prone and a later split expensive.

Options considered:

1. **Microservices from the start** (one service and database per domain). Independent deployment and scaling, but for two people it multiplies Dockerfiles, CI pipelines, deployments, network calls, and distributed transactions (signing up for a shift must check the user and the capacity atomically). None of the domains has a scaling or team reason to be separate today.
2. **A single backend organized by technical layer** (`app/models/`, `app/routers/`, `app/services/` shared by every domain). The simplest start, but domain boundaries are invisible: any file can import any model, and splitting a domain out later means untangling it from every layer.
3. **A single backend organized by domain (modular monolith).** One deployable service and one database, but each domain is a package with its own models, schemas, service, and router, and other domains use it only through its public interface. It keeps the operational simplicity of option 2 and makes boundaries explicit, so a domain can be extracted later if needed.

Within option 3, these details were weighed:

- **Enforcing boundaries:** by convention and code review only, or with an automated import check in CI. Review alone misses a shortcut import easily, especially in large agent-written diffs.
- **Foreign keys across modules:** forbidding them keeps a future extraction cheap but gives up integrity checks the database does for free today; allowing them is the reverse.
- **Authentication dependencies** (`get_current_user`, `require_role`) are needed by every module. Exposing them from the `auth` module makes every module depend on `auth`; putting them in `app/core/` keeps modules independent of each other.
- **Domain events** between modules would decouple them further, but v0 has no consumer that needs them; the first real case is Phase 1 notifications.

## Decision

We will build the backend as **one deployable service, `services/api`, split into domain modules** under `app/modules/<domain>/`.

- **Module layout:** each module has `models.py`, `schemas.py`, `service.py`, and `router.py`, and exposes its `router`, which `app/main.py` mounts under `/api/v1`.
- **Public interface:** a module's public interface is its `service.py` and `schemas.py`. Another module imports only those: service functions take and return Pydantic schemas or primitive values. No module imports another module's `models`, `router`, or queries its tables directly.
- **Shared code:** `app/core/` holds cross-cutting infrastructure only: configuration, the database engine and session, security primitives, and shared FastAPI dependencies, including `get_current_user` and `require_role`. It contains no domain logic and imports no module.
- **Data:** one PostgreSQL database and one Alembic migration history. Each table is owned by exactly one module, and only that module reads it through queries or writes to it. Foreign keys from one module's tables to another's are allowed (for example `shift_assignments.user_id → users.id`).
- **Communication between modules:** direct in-process calls to the other module's service, inside the same database transaction when needed. We will not add domain events in v0; the notifications work in Phase 1 decides whether to introduce them.
- **Enforcing boundaries:** CI checks these import rules with `import-linter` contracts (a new dev dependency of `services/api`), so a violation fails the build.
- **Extracting a module** into `services/<name>/` with its own image requires a new ADR and a concrete reason: it needs to scale or be deployed independently, it needs a different runtime, or another team owns it.

## Consequences

Easier:

- One image, one deployment, one database, one CI pipeline: local setup and the first GCP deployment stay simple.
- Operations that span domains (signing up for a shift with a capacity check) are a single database transaction.
- Parallel work maps to modules: two sessions working on different modules rarely touch the same files.
- Boundary violations are caught in CI instead of depending on the reviewer noticing them.
- A module with a clean interface can be extracted later without rewriting its callers' logic, only how they call it.

Harder:

- `import-linter` is one more dependency and one more config to keep up to date: every new module needs its contract.
- Going through another module's service instead of joining its tables can cost extra queries (for example, listing shifts with the names of assigned volunteers). We accept that until a measured problem appears.
- Cross-module foreign keys make extracting a module more expensive: the extraction ADR has to replace them (for example with IDs validated through an API).
- `app/core/` can turn into a dumping ground. Anything that knows about a domain belongs in that domain's module, not in `core`.
- All modules share one process and one database: a slow query or a crash in one domain affects all of them, and they scale together.
- Alembic is a single history shared by all modules, so only one session at a time may generate migrations (already a rule in `AGENTS.md`).

Pending decisions:

- Whether to introduce domain events, and how background and scheduled work runs (email notifications and reminders in Phase 1).
- The GCP deployment target (Cloud Run + Cloud SQL or other).
