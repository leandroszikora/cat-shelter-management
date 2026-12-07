# 0003. Use a modular backend split by domain

Date: 2026-12-07

## Status

Proposed

## Context

- Two engineers build the project, each with their own coding agent, often in parallel sessions. There is no dedicated ops person.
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
- **Public interface of a module:** only its service (forcing other modules to receive dicts or duplicated types), its service plus its Pydantic schemas, or an explicit facade file per module. The schemas are already the API's DTOs, so sharing them between modules duplicates nothing.
- **Enforcing boundaries:** by convention and code review only, with ruff's banned-imports list, or with `import-linter` contracts in CI. Review alone misses a shortcut import easily, especially in large agent-written diffs, and a banned-imports list can't express "module A may not import module B's models" without listing every pair.
- **Foreign keys across modules:** forbidding them keeps a future extraction cheap but gives up integrity checks the database does for free today; allowing them is the reverse. With foreign keys, what happens on delete also crosses modules: a cascade from one module could silently erase another module's data. The shift history must also survive a user's removal (who was on which shift).
- **Authentication dependencies** (`get_current_user`, `require_role`) are needed by every module. Exposing them from the `auth` module makes every module depend on `auth`; putting them in `app/core/` keeps modules independent of each other.
- **Domain events** between modules (an in-process bus, or an outbox processed by a worker) would decouple them further, but v0 has no consumer that needs them; the first real case is Phase 1 notifications.
- **Rules that pull against each other:** `get_current_user` must read the `users` table on every request (to cut off deactivated users at once), yet `core` must not import modules; a cross-module call must share one transaction, yet services exchange only DTOs; Alembic needs every module's models in one `MetaData`, yet no module may import another's models. Decoding only the JWT in `core` would avoid the first tension, but a deactivated user or a role change would keep working until the token expires.
- **Data access inside a module:** services using the SQLAlchemy session directly (less code, but business rules and queries mixed, and every rule needs a real database to test), a repository only where queries get complex (inconsistent across modules), or a repository in every module.

## Decision

We will build the backend as **one deployable service, `services/api`, split into domain modules** under `app/modules/<domain>/`.

- **Module layout:** each module has five files with one responsibility each:
  - `router.py`: HTTP only. It parses the request into DTOs, calls the service, and maps the result or a domain error to a response. `app/main.py` mounts every module's `router` under `/api/v1`.
  - `service.py`: the business rules (capacity, who may do what, state changes), as a service class plus a provider function (`get_<module>_service`) that FastAPI `Depends` uses to build it with its repository and any other module's service it needs.
  - `repository.py`: every SQLAlchemy query and write for the module's tables. The repository receives the request's session, and the service receives its repository, through `Depends`, so tests can replace either with a fake.
  - `models.py`: the SQLAlchemy models (tables).
  - `schemas.py`: the Pydantic DTOs.
- **Public interface:** a module's public interface is its `service.py` (the service class and its provider) and `schemas.py`. Another module imports only those, and receives the service through `Depends`: service methods take and return Pydantic schemas or primitive values. No module imports another module's `models`, `repository`, or `router`, or queries its tables directly.
- **Shared code:** `app/core/` holds cross-cutting infrastructure only: configuration, the database engine and session, security primitives (token handling, password hashing, the role enum), and shared FastAPI dependencies, including `get_current_user` and `require_role`. It contains no domain logic and imports no module.
- **Current user:** `core` defines a `CurrentUserProvider` protocol and a placeholder dependency for it; `get_current_user` decodes the JWT and asks the provider for the user. The `users` module implements the provider with its repository (which excludes deactivated and deleted users), and `app/main.py` wires it in with `app.dependency_overrides`. The database is read on every authenticated request, so deactivating a user or changing their role takes effect immediately.
- **Roles:** the `Role` enum lives in `core` because it is the authorization vocabulary every module uses to protect its endpoints (`require_role(Role.COORDINATOR)`); `users` only stores it. Putting it in `users` would make every module depend on `users`.
- **Data:** one PostgreSQL database and one Alembic migration history. Each table is owned by exactly one module, and only that module's repository reads or writes it.
- **Migrations:** `migrations/env.py`, outside the `app` package, is the only place that imports every module's `models` to build the `MetaData` for autogenerate. `app/core/db.py` defines the declarative `Base` and imports no models.
- **Foreign keys across modules** are allowed (for example `shift_assignments.user_id → users.id`). Every one declares its `ON DELETE` explicitly, and the default for a cross-module key is `RESTRICT`: an operation in one module never cascades into another module's data. Inside a module, `CASCADE` is fine where the child has no meaning without its parent (deleting a shift deletes its assignments). Rows that other modules reference for their history are not deleted physically: users are soft-deleted (marked inactive or deleted), so the shift history keeps who was on each shift. ORM `relationship()` across modules is not allowed, since it needs the other module's model class: data from another module comes through its service.
- **Communication between modules:** direct in-process calls to the other module's service.
- **Transactions:** one SQLAlchemy session per request, from `core.db.get_db`. FastAPI caches a dependency within a request, so every repository and service built for that request shares the same session, and a cross-module operation is one transaction without passing a `Session` around. `get_db` is the unit of work: it commits once the endpoint returns, before the response is sent (a failed commit returns an error, never a false success), and rolls back on any exception. Services and repositories never commit. We will not add domain events in v0; the notifications work in Phase 1 decides whether to introduce them.
- **Enforcing boundaries:** CI checks these import rules with `import-linter` contracts (a new dev dependency of `services/api`), so a violation fails the build.
- **Extracting a module** into `services/<name>/` with its own image requires a new ADR and at least one concrete reason: it needs to scale independently, it needs to be deployed independently, it needs a different runtime or technology, it holds sensitive data that must be isolated from the rest, or another team owns it.

## Consequences

Easier:

- One image, one deployment, one database, one CI pipeline: local setup and the first GCP deployment stay simple.
- Operations that span domains (signing up for a shift with a capacity check) are a single database transaction.
- Parallel work maps to modules: two sessions working on different modules rarely touch the same files.
- Boundary violations are caught in CI instead of depending on the reviewer noticing them.
- Business rules can be unit-tested against a fake repository; the queries are tested once, in the repository, against PostgreSQL.
- The shift history stays complete after a user is removed, and the database itself blocks a delete that would break it.
- A module with a clean interface can be extracted later without rewriting its callers' logic, only how they call it.

Harder:

- `import-linter` is one more dependency and one more config to keep up to date: every new module needs its contract.
- The repository layer adds a file and some boilerplate to every module, even simple ones.
- Soft-deleted users stay in the database: every query for active users (login, lists, the volunteer picker) has to exclude them, which the `users` repository does in one place. Keeping their personal data indefinitely needs an answer before production (see pending decisions).
- Going through another module's service instead of joining its tables can cost extra queries (for example, listing shifts with the names of assigned volunteers). We accept that until a measured problem appears.
- Cross-module foreign keys make extracting a module more expensive: the extraction ADR has to replace them (for example with IDs validated through an API).
- Every authenticated request reads the user from the database; cheap at this scale, and the price of revoking access immediately.
- The commit happens in a dependency, not where the data changes: an endpoint that needs two separate transactions has to say so explicitly, and a test must prove the commit runs before the response is sent.
- Without cross-module `relationship()`, loading related data from another module takes a service call instead of an ORM attribute.
- `app/core/` can turn into a dumping ground. Anything that knows about a domain belongs in that domain's module, not in `core`.
- All modules share one process and one database: a slow query or a crash in one domain affects all of them, and they scale together.
- Alembic is a single history shared by all modules, so only one session at a time may generate migrations (already a rule in `AGENTS.md`).

Pending decisions:

- Whether to introduce domain events, and how background and scheduled work runs (email notifications and reminders in Phase 1).
- The GCP deployment target (Cloud Run + Cloud SQL or other).
- Anonymizing a removed user's personal data on request (name replaced, email and phone cleared) while keeping their shift history: Phase 1.
