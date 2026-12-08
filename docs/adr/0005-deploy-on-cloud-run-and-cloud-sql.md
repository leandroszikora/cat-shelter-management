# 0005. Deploy on Cloud Run and Cloud SQL

Date: 2026-12-08

## Status

Proposed

## Context

- Alongside `local` (Docker Compose), we need a Google Cloud runtime architecture in `europe-west1` for `staging` (deployed starting in `v0`, see ADR 0004) and `prod` (defined in Terraform now and provisioned for production release in Phase 1, `docs/roadmap.md`).
- Traffic for a single cat shelter's volunteer shift calendar is bursty and low-volume for most of the day, so idle compute fees dominate if servers or load balancers run 24/7.
- A two-engineer team does not want to patch OS images, manage Kubernetes control planes, or maintain database backups by hand.
- Authentication uses JWTs stored in `httpOnly`, `Secure`, `SameSite=Lax` cookies (`AGENTS.md`). Because `run.app` is on the Public Suffix List, two separate `*.run.app` services are cross-site: browsers do not send `SameSite=Lax` cookies on cross-site `fetch`/XHR requests, and Safari and Firefox block third-party `SameSite=None` cookies by default. The browser must therefore talk to a **single origin** from day one, before any custom domain exists.

Options considered:

1. **Google Kubernetes Engine (GKE) Autopilot + Cloud SQL.** Full Kubernetes orchestration and single-origin Ingress, but GKE cluster management fees (~USD 73/month per cluster after any free-tier credit, as of December 2026) and manifest complexity are disproportionate for two containers.
2. **Single Compute Engine VM running Docker Compose.** Mirrors `local` and can run cheaply on an `e2-small`/`e2-micro` VM, but shifts OS patching, TLS renewal, zero-downtime deploys, container supervision, and PostgreSQL backups/point-in-time recovery onto the two-person team.
3. **Cloud Run (`api`) + Cloud Storage & Cloud CDN behind a Global External Application Load Balancer (`frontend`) + Cloud SQL.** Single origin via URL map, but a Global External HTTPS Load Balancer adds ~USD 18/month per environment in fixed forwarding-rule fees (as of December 2026) plus SPA fallback routing setup.
4. **Firebase Hosting (`frontend` SPA with `/api/**` rewrite to Cloud Run `api`) + Cloud SQL.** Gives a single origin, CDN, and managed TLS with no Load Balancer fee, but introduces Firebase Hosting configuration, the Firebase CLI, and a second deployment pipeline outside our Artifact Registry container workflow.
5. **Single Cloud Run service (FastAPI serving both `/api/*` and compiled SPA static files) + Cloud SQL.** Single origin with one service, but couples frontend-only UI releases and rollbacks to backend container deployments and serves static assets through Python workers.
6. **Two Cloud Run v2 services (`frontend` unprivileged Nginx serving the SPA and reverse-proxying `/api/*` to `api`) + Cloud SQL for PostgreSQL 16 + Artifact Registry + Secret Manager.** Single browser origin from day one on `*.run.app` without a Load Balancer fee or Firebase, independent container images in Artifact Registry, managed TLS, and scale-to-zero.

For Cloud SQL connectivity, we also compared **Cloud Run's built-in Cloud SQL Auth Proxy connector over public IP** (zero authorized networks, IAM/SSL encryption, no VPC required, direct laptop `cloud-sql-proxy` access) against **Private IP over Direct VPC Egress** (no public IPv4 exposed on the database instance at all).

## Decision

We will deploy each Google Cloud environment (`staging` in `v0`, `prod` upon production release) in `europe-west1` (configurable per environment) using:

- **Cloud Run (v2) with same-origin Nginx reverse proxy:** two services per environment (`frontend` and `api`), both scaling to zero (`min_instances = 0`) by default. The browser accesses only the `frontend` Cloud Run origin: its unprivileged Nginx container serves the compiled React SPA and reverse-proxies `/api/*` over HTTPS (`API_UPSTREAM_URL` with TLS SNI) to the `api` Cloud Run service, making `SameSite=Lax`, `Secure`, `httpOnly` session cookies work from day one on default `*.run.app` URLs and eliminating CORS for browser traffic.
- **Cloud Run (v2) Job for database migrations:** schema migrations (`uv run alembic upgrade head`) run in a dedicated Cloud Run v2 Job (`migrations`) triggered by the deployment workflow before deploying a new `api` Cloud Run revision; if the migration job fails, the deployment aborts before new revisions receive traffic.
- **Cloud SQL for PostgreSQL 16 on private IP:** `POSTGRES_16` configured with private IP only (`ipv4_enabled = false`, `ssl_mode = "ENCRYPTED_ONLY"`), reached from both the `api` service and the `migrations` job via Direct VPC Egress (`PRIVATE_RANGES_ONLY`) over a custom VPC and Private Service Access peering, with automated daily backups and deletion protection + Point-in-Time Recovery enabled in `prod`.
- **Artifact Registry:** regional Docker repository storing versioned `api` and `frontend` images with automatic cleanup policies for old untagged digests.
- **Secret Manager:** stores `DATABASE_URL` and `SECRET_KEY` (without a duplicate standalone database-password secret, so credentials exist in a single secret per rotation), injected into `api` and `migrations` via secret-level `roles/secretmanager.secretAccessor` on a dedicated least-privilege runtime service account.

## Consequences

- **Working cookie auth from day one, zero server maintenance:** Google Cloud manages TLS certificates, HTTP/2 load balancing, container scaling, OS security patches, and PostgreSQL backups, and the Nginx `/api/*` proxy keeps all browser requests on a single origin so `SameSite=Lax` cookies work immediately in `staging` without waiting for a custom domain (mapping a custom domain to `frontend` later remains an optional DNS/domain decision).
- **Intra-region proxy hop:** API requests traverse `frontend` Nginx → `api` Cloud Run inside `europe-west1`, adding a minor intra-region network hop and meaning an idle environment wakes both `frontend` and `api` on the first cold request.
- **Dated monthly cost profile (as of December 2026, `europe-west1` list prices):** Cloud Run scales to zero when idle, avoiding the ~USD 18/month Global Load Balancer fee and ~USD 73/month GKE cluster fee. Cloud SQL is the primary fixed monthly cost at **~USD 10–12/month** in `staging` (`db-f1-micro`, zonal, 10 GB SSD) and **~USD 30–35/month** in `prod` (`db-g1-small`, zonal, 20 GB SSD) once `prod` is provisioned after `v0`.
- **Private IP networking and admin-access trade-offs:** keeping Cloud SQL off the public internet requires provisioning a custom VPC, subnet, Private Service Access `/16` IP range, and `servicenetworking.googleapis.com` peering in Terraform, plus Direct VPC Egress on both `api` and `migrations`. Unlike the public-IP Cloud SQL Auth Proxy, engineers cannot connect `psql` directly from a laptop; ad-hoc database inspection or emergency admin access requires either an on-demand Cloud Run Job in the VPC or tunneling through a temporary IAP TCP-forwarded micro bastion VM.
- **Cold starts and safe schema rollouts:** with `min_instances = 0`, the first request after an idle period incurs a 1–3 second cold start (`min_instances` is configurable if `prod` later needs a warm instance). Running `alembic upgrade head` in the pre-deploy `migrations` Cloud Run Job prevents concurrent migration races when `api` scales out horizontally, at the cost of requiring forward/backward-compatible migrations during rolling revision switches.
