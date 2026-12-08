# AGENTS.md

Shared guide for **every coding agent** working in this repo (Claude Code, Antigravity, or others) and for the people on the team. Claude-specific notes go in `CLAUDE.md`; everything else goes here.

> If a convention, an architecture decision, or a command changes, **update this file in the same commit**.

## Project

A web application to manage a cat shelter. We start with **volunteer shift scheduling** and will add features from there (cat records, adoptions, etc.).

- Login is required. What each person can do depends on their **role**.
- Initial roles: `volunteer` and `coordinator`.
- Phases and deliverables: [docs/roadmap.md](docs/roadmap.md).
- What each role can do: [docs/permissions.md](docs/permissions.md). Check it before touching authorization, and update it in the same PR when a permission changes. There is no public sign-up: coordinators create users. Authorization is **always** enforced in the backend; the frontend only hides what doesn't apply.

## Team and workflow

- Two engineers, each with their own agent, committing to the **same repo**.
- **Every change reaches `main` through a pull request** ([ADR 0002](docs/adr/0002-merge-changes-into-main-through-pull-requests.md), [ADR 0009](docs/adr/0009-protect-main-with-a-github-ruleset.md)). Nobody pushes to `main`, not even small fixes.
  - Small PRs, small and frequent commits; every commit leaves the repo working (lint and tests green).
  - Code PRs: the author merges once lint and tests are green; a review from the other person is welcome but not required.
  - **Guardrail PRs need the other person's approval:** any PR touching `AGENTS.md`, `CLAUDE.md`, `.agents/skills/`, `.claude/settings.json`, `.githooks/`, `.github/` (CI workflows, Dependabot), `.pre-commit-config.yaml`, `docs/adr/`, or the Alembic folder (`services/api/migrations/`). CI is what makes "the author merges once lint and tests are green" meaningful, so loosening it needs the other person's approval. ADR PRs too (next point). If a conflict with `main` is resolved after approval, the PR needs a new approval before it is merged. `.github/CODEOWNERS` lists these paths and the ruleset requires code owner review, so GitHub enforces the approval ([ADR 0010](docs/adr/0010-require-approval-on-guardrails-with-codeowners.md)); when you change this list, change `CODEOWNERS` in the same PR.
  - Merge with **rebase and merge** (linear history, individual commits kept).
  - Never `push --force` to `main`; `--force-with-lease` on your own branch is fine.
  - If a task touches many layers or will take more than a day, let the other person know.
- **ADRs** go through their own pull request, which the other person (and their agent) must approve before it is merged; the `Accepted` status is its last commit. Workflow: [docs/adr/README.md](docs/adr/README.md#workflow).
- **Local checks:** `.githooks/pre-commit` runs the hooks in `.pre-commit-config.yaml` (ruff, whitespace, YAML, large files, gitleaks) on staged files. Don't run `pre-commit install`: it refuses to work while `core.hooksPath` is set. CI runs the same checks on every PR.
- **Enforcement:** the repo is public, and a GitHub ruleset on `main` ([ADR 0009](docs/adr/0009-protect-main-with-a-github-ruleset.md)) requires a pull request, the `Backend` and `Repository checks` CI jobs to pass, rebase-only merges, and linear history, and blocks force pushes and deletion, with no bypass, not even for the owner. If you rename or add a required CI job, update the ruleset in the same PR. Guardrail and ADR PRs also need a code owner's approval ([ADR 0010](docs/adr/0010-require-approval-on-guardrails-with-codeowners.md)); other PRs need none. Locally, a versioned `pre-push` hook rejects pushes to `main` before GitHub does, and `.claude/settings.json` denies those pushes to Claude Code. Enable the hook once per clone: `git config core.hooksPath .githooks` (a person runs it: agents are denied changing `core.hooksPath`). Don't bypass it (`--no-verify`).

### Parallel sessions (`git worktrees`)

When running multiple agent sessions (e.g. Claude Code and Antigravity) in parallel on the same machine, isolate each session in its own **sibling worktree**:

- **Main checkout (`cat-shelter-management/`):** stays clean on `main`. Use it only to create and remove worktrees, merge PRs, and pull.
- **One worktree + one short-lived branch per task:** create sibling folders under `../cat-shelter-wt/<task>` on branches named `<type>/<task>`, where `<type>` is a Conventional Commits type (e.g. `feat/api-health`, `chore/docker-setup`).
- **This convention applies to every agent.** Don't use an agent's built-in worktree feature (e.g. Claude Code's) unless it creates worktrees with these paths and branch names.

```bash
# 1. From the main checkout: create a worktree from up-to-date main
git fetch origin
git worktree add ../cat-shelter-wt/<task> -b <type>/<task> origin/main
# Copy the gitignored local files you use (once they exist):
cp .env ../cat-shelter-wt/<task>/.env
cp .claude/settings.local.json ../cat-shelter-wt/<task>/.claude/

# 2. Inside the worktree: work, run lint + tests, and commit

# 3. Inside the worktree: rebase onto latest main (re-run lint + tests if it pulled in changes),
#    push the branch, and open a PR
git fetch origin
git rebase origin/main
git push -u origin <type>/<task>        # after a rebase of a pushed branch: --force-with-lease
gh pr create --fill

# 4. From the main checkout, once the PR can be merged: remove the worktree, merge, and update main
git worktree remove ../cat-shelter-wt/<task>
gh pr merge <PR> --rebase --delete-branch
git pull --ff-only origin main
```

To avoid non-git conflicts across parallel sessions:

- **Disjoint scope:** don't assign two parallel sessions to edit the same module or shared root files (`AGENTS.md`, `docker-compose.yml`, `pyproject.toml`, `package.json`) at the same time.
- **Alembic migrations:** only **one** session at a time may generate migrations, so we don't end up with parallel Alembic heads.
- **Docker Compose & ports:** Compose derives the project name from the folder, so each worktree already gets its own containers and volumes. That also means **each worktree starts with an empty database** (run migrations and seeds there). What collides are the host ports: to run several worktrees at once, give each one its own `API_PORT`, `FRONTEND_PORT`, and `DB_PORT` in its `.env` (and the matching port in `CORS_ORIGINS`).

## Stack

| Layer | Technology |
|---|---|
| Backend / API | Python 3.12, FastAPI, SQLAlchemy 2.x, Alembic, Pydantic v2 |
| Database | PostgreSQL 16 |
| Frontend | React + TypeScript + Vite, Tailwind CSS v4 fed by design tokens ([ADR 0011](docs/adr/0011-style-the-frontend-with-tailwind-and-design-tokens.md)) |
| Local environment | Docker + Docker Compose |
| Production | Google Cloud (exact target TBD) |
| Tooling | `uv` (Python deps), `ruff` (lint/format), `pytest`; `npm`, ESLint, Prettier, Vitest |

The stack will evolve: when something changes, record it here and, if it's a significant decision, in an ADR (`docs/adr/`, Nygard template, `.agents/skills/adr` skill).

## Repo layout

```
.
├── AGENTS.md            # this guide (shared by all agents)
├── CLAUDE.md            # Claude Code-specific notes only
├── README.md
├── docker-compose.yml   # full local environment
├── .env.example         # sample environment variables (never commit .env)
├── .agents/
│   └── skills/          # skills shared across agents (source of truth)
├── .claude/
│   └── skills -> ../.agents/skills   # symlink so Claude Code finds them
├── docs/
│   ├── roadmap.md       # phases, versions, and deliverables
│   ├── architecture.md  # architecture overview: components, modules, auth, dates
│   ├── design.md        # design system: Figma → tokens and components
│   ├── permissions.md   # what each role can do
│   └── adr/             # architecture decisions (Nygard, NNNN-imperative-verb-phrase.md)
├── services/
│   └── api/             # main backend (FastAPI)
│       ├── app/
│       │   ├── core/        # config, security, db, shared dependencies
│       │   └── modules/     # one package per domain: auth, users, shifts, ...
│       │       └── <domain>/  router.py, service.py, repository.py, models.py, schemas.py
│       ├── migrations/      # Alembic
│       └── tests/
├── design/
│   └── figma-make/      # snapshot of the Figma Make prototype's code (reference only, never edited by hand)
├── frontend/            # React app
│   └── src/
│       ├── api/         # HTTP client and types
│       ├── features/    # one folder per domain: auth, shifts, users, ...
│       ├── components/  # reusable UI components (design system)
│       └── routes/
└── infra/               # GCP deployment (later)
```

> `services/`, `frontend/`, and `infra/` are created by the v0.1 tasks.

### Architecture

The big picture (components, request lifecycle, auth flow, dates and time zones) is in [docs/architecture.md](docs/architecture.md); the rules agents follow day to day are below.

- We start with **one modular backend** (`services/api`) split by domain, not with many microservices ([ADR 0003](docs/adr/0003-use-modular-backend.md)).
- **Inside a module:** `router.py` (HTTP only) → `service.py` (business rules: a service class plus its `get_<module>_service` provider) → `repository.py` (all SQLAlchemy queries) → `models.py`; DTOs in `schemas.py`. Repositories and services are injected with `Depends`. `app/main.py` mounts each module's `router`.
- **Transactions:** one session per request (`core.db.get_db`) shared by every repository in that request; `get_db` commits before the response is sent and rolls back on errors. Services and repositories never commit.
- **Between modules:** another module may import only `service` and `schemas`, never `models`, `repository`, or `router`, and receives the other service through `Depends`. `import-linter` checks this in CI. Modules call each other directly (no domain events in v0). No ORM `relationship()` across modules.
- `app/core/` is shared infrastructure only (config, db, security primitives, the role enum, shared dependencies such as `get_current_user` and `require_role`): no domain logic, no imports from modules. `get_current_user` relies on a `CurrentUserProvider` protocol that the `users` module implements, wired in `app/main.py`.
- Only `migrations/env.py` imports every module's `models` (for Alembic autogenerate).
- One database and one Alembic history; each table belongs to one module. Foreign keys across modules are allowed, always with an explicit `ON DELETE` (`RESTRICT` by default across modules). Users are soft-deleted, never deleted physically, so shift history is kept.
- When a domain has a real reason to be split out (independent scaling or deployment, a different runtime, isolating sensitive data, another team), it moves to `services/<name>/` with its own Docker image. That decision is recorded in an ADR.
- The API is REST/JSON, versioned under `/api/v1`. The frontend only talks to the API.
- Auth: session via a JWT in an `httpOnly` cookie, passwords hashed with Argon2.
- Dates and times: stored in UTC (`timestamptz`); the shelter's time zone is configurable and conversion happens at display time.

## Commands

> Filled in as phase v0.1 is implemented. Keep this section up to date.

```bash
git config core.hooksPath .githooks   # first time only: blocks pushes to main and runs pre-commit on each commit (needs uv)
cp .env.example .env            # first time only
docker compose up --build       # starts db + api (frontend once it exists), runs migrations; ports from .env
docker compose down             # stops it; add -v to also delete the database volume
docker compose exec api uv run pytest   # needs Postgres: uses TEST_DATABASE_URL, or DATABASE_URL's server + "<db>_test"
docker compose exec api uv run ruff check .
docker compose exec api uv run ruff format --check .
docker compose exec api uv run alembic upgrade head
docker compose exec api uv run alembic revision --autogenerate -m "<message>"   # review the generated file before committing
docker compose exec api uv run alembic check   # fails if a model changed without a migration (also a test)
```

Without Docker, run the same commands from `services/api` with `uv run ...`, pointing `DATABASE_URL` (and `TEST_DATABASE_URL` for the tests) at a reachable Postgres. The tests drop and recreate the test database's schema, so they refuse any database whose name doesn't end in `_test`.

## Conventions

- **Language:** code, identifiers, comments, tables, endpoints, commit messages, and all Markdown in the repo are in **English**. The **UI** is in Catalan (default), Spanish, and English ([ADR 0008](docs/adr/0008-internationalize-the-frontend-with-react-i18next.md)): components never contain UI text, they use `t("key")` with the texts in `frontend/src/locales/{ca,es,en}.json`, and every new key goes into all three files. New or changed translations are reviewed by a speaker of each language before the PR is merged; the PR's author counts as the reviewer for a language they speak.
- **Commits:** [Conventional Commits](https://www.conventionalcommits.org/) scoped by layer: `feat(api): ...`, `fix(frontend): ...`, `chore(infra): ...`, `docs: ...`. Commit types drive releases (next point), so pick them carefully: `fix` → patch, `feat` → minor, `!` or a `BREAKING CHANGE:` footer → major. Split a change that spans both apps into one commit per app where possible. In PRs that touch an app, squash fixes to an earlier commit before merging (`git commit --fixup` + `git rebase --autosquash`); this doesn't apply to ADR or guardrail PRs, whose review commits are kept.
- **Versioning and releases** ([ADR 0007](docs/adr/0007-version-apps-independently-with-release-please.md)): the API and the frontend are versioned independently with SemVer, tagged `api-vX.Y.Z` and `frontend-vX.Y.Z`. release-please computes every bump from the commits, routing each commit to an app by the paths it touches, and keeps one release PR per app; merging it tags the release. Never edit a version or a `CHANGELOG.md` by hand. The only override is a `Release-As: X.Y.Z` footer on a commit that touches that app's folder (e.g. for `1.0.0`).
- **Python:** type hints everywhere, `ruff` as linter and formatter, `pytest` tests in `tests/` next to each module.
- **TypeScript:** `strict: true`, function components, ESLint + Prettier.
- **Database:** every schema change goes through an Alembic migration; never edit a migration that has already been pushed to `main`. Repositories get the request's session through `app.core.db.DbSession` (never `Depends(get_db)` directly: the alias sets the scope that commits before the response is sent). Models inherit from `app.core.db.Base` and live in `app/modules/<domain>/models.py`, where `migrations/env.py` finds them. `get_db` commits whenever the path operation doesn't raise, so reject a request by raising (`HTTPException` or a domain error), never by returning an error response. `DbSession` is a sync session: path operations that use it are `def`, not `async def`, so queries don't block the event loop.
- **Secrets:** never in the repo. New variables are documented in `.env.example`.
- **No personal names:** team members are referred to by role, never by name, in everything committed or posted to GitHub (rule 10 below).
- **Design:** the visual design lives in a private Figma file. Never commit Figma links. Implement designs with the `figma-to-code` skill and follow [docs/design.md](docs/design.md): components use design tokens only, no hardcoded colors or sizes. The Figma Make prototype's code is synced into `design/figma-make/` with the same skill; it is a reference that `frontend/` never imports.

### Backend design

- **API** ([ADR 0006](docs/adr/0006-design-the-http-api-as-resource-oriented-rest.md)): resource-oriented REST under `/api/v1`, plural nouns, no verbs in paths; `PATCH` for updates (no `PUT`); actions as sub-resources (`POST /shifts/{id}/assignments`); `me` aliases the current user (`/users/me`); only `POST /auth/login` and `/auth/logout` are verbs.
  - Pydantic DTOs (`<Resource>Create` / `Update` / `Read`) on every request and response, `snake_case` fields, never ORM objects.
  - Errors are RFC 9457 problem details with a stable `code`; the frontend shows messages by `code`, never the `detail` text.
  - Collections return `{"items", "total", "limit", "offset"}`.
  - Session cookie is `httpOnly`, `SameSite=Lax`, `Secure` outside local; state-changing requests must be `application/json` (else `415`); CORS uses an explicit origin list.
  - Times are UTC in the API; the frontend displays them in the shelter's time zone from `GET /settings`.
  - Frontend types are generated with `openapi-typescript` from the `openapi.json` that `python -m app.export_openapi` writes; CI fails if they are stale.
- **Responsibilities and dependencies** (SOLID, applied to our layout; [ADR 0003](docs/adr/0003-use-modular-backend.md)):
  - Routers only translate HTTP: parse the request, call the service, map the result or the error to a status code.
  - Services hold the business rules and never run queries or touch the session directly.
  - Repositories are the only place that queries the database.
  - Every layer receives what it depends on (repositories, other services, settings, a clock) through FastAPI `Depends` or arguments, never by importing globals, so tests can replace it.
  - Add behavior by adding code (a new module, a new strategy) rather than by growing `if` chains in existing code.
- **Design patterns:** use a pattern when it solves a problem the code has now, not one it might have. When you see one that fits, propose it before introducing it: name the pattern, the problem it solves here, and what it costs. Patterns already in play: dependency injection (`Depends`), DTOs, repository per module, and a session per request as the unit of work ([ADR 0003](docs/adr/0003-use-modular-backend.md)).

## Rules for agents

1. Read this file and make sure you understand the task's acceptance criteria before starting.
2. Don't commit, push, open or merge a PR unless the person asked you to. Never push to `main` or bypass the `pre-push` hook.
3. Before calling something done: run lint and tests for the layer you touched and report the actual result.
4. Schema change ⇒ new migration. API change ⇒ update the frontend types.
5. Don't add new dependencies without mentioning and justifying them.
6. When the person makes an architecture or process decision, say whether it deserves an ADR and why; if they confirm, write it with the `adr` skill in its own PR. Never mark an ADR `Accepted` until the reviewer has approved the PR. Before an architecture change, check `docs/adr/README.md`; don't contradict an accepted ADR without proposing to supersede it.
7. Skills, reusable prompts, and shared workflows go in `.agents/skills/<name>/SKILL.md`, not in agent-specific folders.
8. When working in parallel sessions, check your current branch (`git branch --show-current`) before editing: never edit directly on `main`, stay strictly inside your assigned worktree, and don't create, remove, or merge worktrees unless asked.
9. If you discover a new convention or something non-obvious about the project, propose adding it to this file.
10. **Hard rule: no personal names.** Never write team members' names (or other personal data such as emails or phone numbers) in anything that ends up in the repo or on GitHub: code, comments, Markdown, ADRs, commit messages, branch names, and PR or review text. Refer to roles instead: "the author", "the reviewer", "the other engineer". The only exceptions are git author metadata and GitHub handles where a tool requires them (CLI flags such as `--reviewer`, `CODEOWNERS`, workflow config), never in prose.
