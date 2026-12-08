# Cat Shelter Management 🐈

[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)

A web application to manage a cat shelter. The first feature is the volunteer **shift calendar**, with login and role-based permissions (volunteer or coordinator). Cat records, adoptions, and more come later.

## Status

🚧 Version 0 under construction. See [docs/roadmap.md](docs/roadmap.md).

## Stack

- **Backend:** Python 3.12 + FastAPI + SQLAlchemy + Alembic
- **Database:** PostgreSQL
- **Frontend:** React + TypeScript + Vite
- **Local:** Docker Compose · **Production:** Google Cloud

## Running locally

Requirements: Docker and Docker Compose.

```bash
git config core.hooksPath .githooks   # blocks pushes to main (changes go through PRs)
cp .env.example .env
docker compose up --build
```

- Frontend: http://localhost:5173
- API: http://localhost:8000 (docs at http://localhost:8000/docs)

> The services are added during phase v0.1; until then these commands don't start anything.

## Layout

```
services/api/   backend (FastAPI)
frontend/       web app (React)
docs/           roadmap, architecture, design system, and ADRs
design/         Figma Make prototype snapshot (design reference)
infra/          GCP deployment
.agents/        skills shared by the coding agents
```

## Contributing

The team works with coding agents (Claude Code and Antigravity). Conventions, commands, and rules are in [AGENTS.md](AGENTS.md); Claude-specific notes are in [CLAUDE.md](CLAUDE.md).

## License

[MIT](LICENSE)
