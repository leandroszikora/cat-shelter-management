# Roadmap

This document summarizes the phases and what "done" means for each.

## Version 0 — Shift calendar MVP (local)

Goal: a coordinator can add volunteers and publish shifts; volunteers log in, see the calendar, and sign up. Everything runs with `docker compose up`.

### v0.1 — Foundations
- Repo layout, AGENTS.md / CLAUDE.md, conventions.
- `docker compose` with Postgres + API + frontend, with hot reload. Host ports (`API_PORT`, `FRONTEND_PORT`, `DB_PORT`) configurable in `.env` so parallel worktrees can run side by side.
- FastAPI app with `/health`, environment-based config, SQLAlchemy + Alembic.
- React + TS + Vite frontend with routing, base layout, and API client.
- Lint, format, and tests on both layers + CI on GitHub Actions.

**Done when:** a clean clone starts everything with `docker compose up` and CI is green.

### v0.2 — Authentication and roles
- User model with `volunteer` / `coordinator` role.
- Login / logout / `/me` with a JWT in an httpOnly cookie; Argon2 password hashing.
- Role-based authorization in the backend.
- Coordinator: create, deactivate, and change the role of users. Seed for the first coordinator.
- Frontend: login, protected routes, role-based menu, volunteer management.
- Design system foundations (colors, typography, components).
- UI in Catalan, Spanish, and English (i18n, ADR 0008), with the language saved in the user's profile.

**Done when:** a coordinator creates a volunteer, the volunteer logs in and only sees what they're allowed to.

### v0.3 — Shifts
- Shift model (start and end as UTC instants, type/title, `capacity`, `min_volunteers`, notes) and assignments. Each shift stores its own start and end. Extra tasks go in the notes as free text.
- Slot templates: the shelter's recurring slots in its local time (by default morning 10:00–12:30 and afternoon 18:00–20:30), editable by coordinators. The coordinator generates a week of shifts from them, then moves, adds, or removes single shifts as needed. Generating a week depends on how calendar day boundaries are computed in the shelter's time zone, still open in [docs/architecture.md](architecture.md): decide it before this work starts.
- Delegates: an `is_delegate` attribute on users (not a role), set by coordinators. Being a delegate doesn't change a user's permissions.
- Coverage: a shift is **covered** when it has at least `min_volunteers` people (2 by default) and at least one delegate. `capacity` is the maximum: sign-ups are blocked when the shift is full.
- API: shift CRUD (coordinator), generating a week from the slot templates, listing by date range with each shift's coverage, sign-up and drop-out with capacity checks, manual assignment.
- Frontend: week/month calendar with coverage status, shift management (coordinator), sign-up and "My shifts" (volunteer).
- Demo data and an end-to-end walkthrough.

**Done when:** the full coordinator → volunteer demo works end to end.

## Phase 1 — Advanced shifts and first deployment
- Recurring shifts (weekly templates).
- Shift swaps / handoffs between volunteers.
- Email notifications and reminders.
- Password recovery and email invitations.
- Deployment to Google Cloud (e.g. Cloud Run + Cloud SQL), environments, and secrets.

## Phase 2+ — Shelter management (ideas)
- Cat records (details, photos, status, health and vaccination history).
- Shift tasks (feeding, cleaning, medication) and a log of what was done.
- Adoptions and foster homes.
- Inventory (food, litter, medication) and donations.
- Reports for coordinators.
