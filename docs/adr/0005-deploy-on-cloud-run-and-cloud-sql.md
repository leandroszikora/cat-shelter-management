# 0005. Deploy on Cloud Run and Cloud SQL

Date: 2026-12-07

## Status

Proposed

## Context

- Phase 1 of the roadmap (`docs/roadmap.md`) deploys the modular FastAPI backend (`services/api`), the React SPA (`frontend`), and PostgreSQL 16 (`AGENTS.md`) to Google Cloud in `europe-west1` across `staging` and `prod`.
- Traffic for a single cat shelter's volunteer shift calendar is bursty and low-volume for most of the day, so idle compute costs dominate if servers run 24/7.
- A two-engineer team does not want to patch OS images, manage Kubernetes control planes, or maintain database backups by hand.
- Authentication uses JWTs stored in `httpOnly`, `Secure` cookies (`AGENTS.md`), so both frontend and API require managed TLS/HTTPS endpoints.

Options considered:

1. **Google Kubernetes Engine (GKE) Autopilot + Cloud SQL.** Provides full Kubernetes orchestration, but GKE cluster management fees (~USD 73/month per cluster after any free-tier credit, as of December 2026) and Kubernetes manifest complexity are disproportionate for two containers.
2. **Single Compute Engine VM running Docker Compose.** Mirrors local development and can be cheap on an `e2-small`/`e2-micro` instance, but shifts OS patching, TLS certificate renewal, zero-downtime deploys, container restarts, and PostgreSQL backups/point-in-time recovery onto the two-person team.
3. **Cloud Run for the API + Cloud Storage & Cloud CDN behind a Global External Application Load Balancer for the frontend + Cloud SQL for PostgreSQL 16.** Serves static SPA assets from object storage/CDN, but a Global External HTTPS Load Balancer adds a fixed base cost (~USD 18/month per environment for forwarding rules, as of December 2026) plus extra URL-map and SPA fallback routing configuration.
4. **Cloud Run for both API and Frontend (static Nginx container) + Cloud SQL for PostgreSQL 16 + Artifact Registry + Secret Manager.** Managed TLS out of the box on both services without a paid Load Balancer, scales to zero when idle (`min_instances = 0` in `staging` and initially in `prod`), keeps both deployments identical container workflows from Artifact Registry, and uses managed PostgreSQL 16 with automated backups and private VPC connectivity.

## Decision

We will deploy the application on Google Cloud in `europe-west1` (configurable per environment) using:

- **Cloud Run (v2)** as two separate services per environment: one running the FastAPI backend (`api`) and one serving the compiled React SPA from a lightweight unprivileged Nginx container (`frontend`), both scaling down to zero when idle by default.
- **Cloud SQL for PostgreSQL 16** with private IP over Direct VPC Egress from the `api` Cloud Run service (no public database IP exposed), automated backups, and deletion protection enabled in `prod`.
- **Artifact Registry** (Docker repository) to store versioned container images built by GitHub Actions.
- **Secret Manager** to store runtime secrets (`DATABASE_URL`, `SECRET_KEY`, database password) injected into the `api` Cloud Run service via a dedicated least-privilege runtime service account.

## Consequences

- Zero server or cluster maintenance: Google Cloud manages TLS certificates, container scaling, HTTP/2 load balancing, OS security patches, and PostgreSQL backups.
- Cost efficiency for shelter-scale traffic: Cloud Run scales to zero when volunteers are not actively browsing shifts, avoiding the fixed ~USD 18/month Global Load Balancer fee per environment and ~USD 73/month GKE cluster fee (as of December 2026). Cloud SQL (`db-f1-micro` in `staging`, configurable tier in `prod`) becomes the primary fixed monthly cost.
- Cold starts: with `min_instances = 0`, the first request after an idle period incurs a container cold start (typically 1–3 seconds for FastAPI/Nginx). If cold starts degrade UX in production, `min_instances` is exposed as a Terraform variable so `prod` can set `min_instances = 1` without architectural changes.
- Cookie and CORS topology: until a shared custom domain (e.g. `app.<shelter>.org` and `api.<shelter>.org`) is mapped to the two Cloud Run services, default `*.run.app` URLs are cross-site under the Public Suffix List, which affects `SameSite=Lax` cookies on XHR requests. Mapping custom subdomains under a single registrable domain (or proxying `/api/*` from the frontend Nginx container to the API Cloud Run URL) resolves same-site cookie delivery; custom domain choice remains pending until the shelter's domain is provided.
- Database migrations (`alembic upgrade head`) should run as a controlled Cloud Run Job or pre-deploy CI step rather than inside every horizontally scaled `api` container startup, avoiding concurrent migration races when multiple revisions spin up.
